import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdminWithPermission, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound, conflict } from '../lib/errors';
import { logAudit } from '../lib/audit';

export const attendanceAssignmentsRouter = Router();
attendanceAssignmentsRouter.use(requireAuth);
attendanceAssignmentsRouter.use(denyPlatformAdmin);

function today(): string {
  return new Date().toISOString().slice(0, 10);
}

const serializeAssignment = (r: { assignment_date: Date }) => ({
  ...r,
  assignment_date: dateOnly(r.assignment_date),
});

function overlaps(aStart: Date, aEnd: Date, bStart: Date, bEnd: Date): boolean {
  return aStart < bEnd && bStart < aEnd;
}

// Admin coverage view (spec section 19): every class with a substitute
// situation in the school for one date. A class with no row here is normal
// (not absent) — the Flutter admin screen cross-references this against the
// full class list to render "Normal" for classes that don't appear.
attendanceAssignmentsRouter.get('/', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'attendance.substitutes'))) return next(forbidden());
    const date = typeof req.query.date === 'string' ? req.query.date : today();
    const classId = typeof req.query.class_id === 'string' ? req.query.class_id : undefined;

    const rows = await db.attendanceAssignment.findMany({
      where: {
        school_id: req.user!.schoolId!,
        assignment_date: new Date(date),
        ...(classId ? { class_id: classId } : {}),
      },
      include: {
        class: { select: { name: true, section: true } },
        regular_teacher: { select: { name: true } },
        substitute_teacher: { select: { name: true } },
      },
      orderBy: { created_at: 'asc' },
    });
    res.json(rows.map(serializeAssignment));
  } catch (err) {
    next(err);
  }
});

// Powers the teacher dashboard's substitute-duty tile/badge (spec section
// 12): today-and-future ACTIVE assignments where the caller is the
// substitute.
attendanceAssignmentsRouter.get('/mine', async (req, res, next) => {
  try {
    if (req.user!.role !== 'teacher') return next(forbidden());
    const rows = await db.attendanceAssignment.findMany({
      where: {
        substitute_teacher_id: req.user!.sub,
        status: 'active',
        assignment_date: { gte: new Date(today()) },
      },
      include: {
        class: { select: { name: true, section: true } },
        regular_teacher: { select: { name: true } },
      },
      orderBy: { assignment_date: 'asc' },
    });
    res.json(rows.map(serializeAssignment));
  } catch (err) {
    next(err);
  }
});

const patchSchema = z.object({
  substitute_teacher_id: z.string().uuid().nullable().optional(),
  status: z.enum(['active', 'cancelled']).optional(),
});

// Admin manual reassign/cancel (spec sections 20/21): bypasses the ranking
// algorithm by design (this is an admin override), but still enforces the
// same hard time-overlap safety check the automatic algorithm uses, since
// the DB's partial unique index (see the migration) can't catch a collision
// when either side lacks a resolvable timetable_slot_id.
attendanceAssignmentsRouter.patch('/:id', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'attendance.substitutes'))) return next(forbidden());
    const body = patchSchema.parse(req.body);
    if (body.substitute_teacher_id === undefined && body.status === undefined) {
      return next(badRequest('at least one of substitute_teacher_id or status is required'));
    }

    const existing = await db.attendanceAssignment.findUnique({ where: { id: req.params.id } });
    if (!existing || existing.school_id !== req.user!.schoolId!) return next(notFound('assignment not found'));

    const data: { status: 'active' | 'cancelled' | 'no_substitute_found'; substitute_teacher_id: string | null; assignment_method: string; assigned_by: string } = {
      status: existing.status,
      substitute_teacher_id: existing.substitute_teacher_id,
      assignment_method: 'manual',
      assigned_by: req.user!.sub,
    };

    if (body.status === 'cancelled') {
      data.status = 'cancelled';
      data.substitute_teacher_id = null;
    } else if (body.substitute_teacher_id === null) {
      data.status = 'no_substitute_found';
      data.substitute_teacher_id = null;
    } else if (typeof body.substitute_teacher_id === 'string') {
      const candidate = await db.profile.findFirst({
        where: { id: body.substitute_teacher_id, school_id: req.user!.schoolId!, role: 'teacher', is_active: true },
      });
      if (!candidate) return next(badRequest('substitute_teacher_id must be an active teacher in this school'));

      const candidateAbsent = await db.teacherAbsence.findFirst({
        where: {
          teacher_id: candidate.id,
          status: 'approved',
          from_date: { lte: existing.assignment_date },
          to_date: { gte: existing.assignment_date },
        },
      });
      if (candidateAbsent) return next(conflict('this teacher is on approved leave that day'));

      if (existing.timetable_slot_id) {
        const anchor = await db.timetableSlot.findUnique({ where: { id: existing.timetable_slot_id } });
        if (anchor) {
          const [busy, elsewhere] = await Promise.all([
            db.timetableSlot.findMany({
              where: { teacher_id: candidate.id, class_id: { not: existing.class_id } },
              select: { start_time: true, end_time: true },
            }),
            db.attendanceAssignment.findMany({
              where: { id: { not: existing.id }, assignment_date: existing.assignment_date, status: 'active', substitute_teacher_id: candidate.id },
              include: { timetable_slot: { select: { start_time: true, end_time: true } } },
            }),
          ]);
          const busyConflict = busy.some((s) => overlaps(s.start_time, s.end_time, anchor.start_time, anchor.end_time));
          const assignmentConflict = elsewhere.some(
            (a) => !a.timetable_slot || overlaps(a.timetable_slot.start_time, a.timetable_slot.end_time, anchor.start_time, anchor.end_time)
          );
          if (busyConflict || assignmentConflict) return next(conflict('this teacher is not free during this class\'s period'));
        }
      } else {
        const elsewhereCount = await db.attendanceAssignment.count({
          where: { id: { not: existing.id }, assignment_date: existing.assignment_date, status: 'active', substitute_teacher_id: candidate.id },
        });
        if (elsewhereCount > 0) return next(conflict('this teacher already has an active substitute assignment that day'));
      }

      data.status = 'active';
      data.substitute_teacher_id = candidate.id;
    } else if (body.status === 'active') {
      data.status = 'active';
    }

    const updated = await db.attendanceAssignment.update({ where: { id: existing.id }, data });

    const admin = await db.profile.findUnique({ where: { id: req.user!.sub }, select: { name: true } });
    await logAudit({
      actorType: 'admin',
      actorId: req.user!.sub,
      actorLabel: admin?.name ?? req.user!.sub,
      action: updated.status === 'cancelled' ? 'substitute.cancelled' : 'substitute.reassigned',
      targetType: 'attendance_assignment',
      targetId: updated.id,
      metadata: {
        previous_substitute_teacher_id: existing.substitute_teacher_id,
        new_substitute_teacher_id: updated.substitute_teacher_id,
      },
    });

    const klass = await db.class.findUnique({ where: { id: updated.class_id }, select: { name: true, section: true } });
    const classLabel = klass ? `${klass.name} - ${klass.section}` : 'the class';
    const dateLabel = dateOnly(updated.assignment_date);

    if (existing.substitute_teacher_id && existing.substitute_teacher_id !== updated.substitute_teacher_id) {
      await db.notification.create({
        data: {
          school_id: req.user!.schoolId!,
          title: 'Substitute assignment updated',
          message: `Your substitute attendance assignment for Class ${classLabel} on ${dateLabel} has been ${updated.status === 'cancelled' ? 'cancelled' : 'reassigned'}.`,
          audience_type: 'user',
          audience_user_id: existing.substitute_teacher_id,
        },
      });
    }
    if (updated.substitute_teacher_id && updated.substitute_teacher_id !== existing.substitute_teacher_id) {
      await db.notification.create({
        data: {
          school_id: req.user!.schoolId!,
          title: 'Substitute attendance assignment',
          message: `You have been assigned to take attendance for Class ${classLabel} on ${dateLabel}.`,
          audience_type: 'user',
          audience_user_id: updated.substitute_teacher_id,
        },
      });
    }

    res.json(serializeAssignment(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
