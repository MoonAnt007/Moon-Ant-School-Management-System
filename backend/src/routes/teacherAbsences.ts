import { Router } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdminWithPermission, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound, conflict } from '../lib/errors';
import { logAudit } from '../lib/audit';
import { withSerializableRetry } from '../lib/withRetry';
import { runSubstituteSearchForAbsence, repairAssignmentsBrokenBy, notifyAssignmentOutcome } from '../services/substituteAssignment';

export const teacherAbsencesRouter = Router();
teacherAbsencesRouter.use(requireAuth);
teacherAbsencesRouter.use(denyPlatformAdmin);

const MAX_ABSENCE_SPAN_DAYS = 60;

const serialize = (r: { from_date: Date; to_date: Date }) => ({
  ...r,
  from_date: dateOnly(r.from_date),
  to_date: dateOnly(r.to_date),
});

// Mirrors leave_requests_select's visibility split: admin sees every school
// row, a teacher sees only their own (server-forced, ignoring any query
// param) — see leaveRequests.ts for the analogous student-leave pattern.
teacherAbsencesRouter.get('/', async (req, res, next) => {
  try {
    const canManage = await isAdminWithPermission(req.user!, 'attendance.substitutes');
    if (!canManage && req.user!.role !== 'teacher') return next(forbidden());

    const where: Prisma.TeacherAbsenceWhereInput = { school_id: req.user!.schoolId! };
    if (!canManage) {
      where.teacher_id = req.user!.sub;
    } else if (typeof req.query.teacher_id === 'string') {
      where.teacher_id = req.query.teacher_id;
    }
    if (typeof req.query.status === 'string') where.status = req.query.status as any;

    const rows = await db.teacherAbsence.findMany({ where, orderBy: { created_at: 'desc' } });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

const submitSchema = z.object({
  teacher_id: z.string().uuid().optional(),
  from_date: z.string().min(1),
  to_date: z.string().min(1),
  reason: z.string().min(1),
});

// Admin (any teacher_id in-school) -> auto-approved, fans out the automatic
// substitute search immediately. Teacher (self only, teacher_id ignored) ->
// pending, awaits admin review below. Mirrors leaveRequests.ts's
// guardian-submits/admin-or-teacher-reviews shape, adapted per the locked
// decision that both admin and the teacher may raise this, but only admin
// approval (immediate or via review) activates it.
teacherAbsencesRouter.post('/', async (req, res, next) => {
  try {
    const body = submitSchema.parse(req.body);
    const isAdminActor = await isAdminWithPermission(req.user!, 'attendance.substitutes');

    let teacherId: string;
    if (isAdminActor) {
      if (!body.teacher_id) return next(badRequest('teacher_id is required'));
      const teacher = await db.profile.findFirst({
        where: { id: body.teacher_id, school_id: req.user!.schoolId!, role: 'teacher' },
      });
      if (!teacher) return next(badRequest('teacher not found in this school'));
      teacherId = body.teacher_id;
    } else if (req.user!.role === 'teacher') {
      teacherId = req.user!.sub;
    } else {
      return next(forbidden());
    }

    const from_date = new Date(body.from_date);
    const to_date = new Date(body.to_date);
    if (Number.isNaN(from_date.getTime()) || Number.isNaN(to_date.getTime())) return next(badRequest('invalid date'));
    if (to_date < from_date) return next(badRequest('to_date must be on or after from_date'));
    const spanDays = Math.round((to_date.getTime() - from_date.getTime()) / 86400000) + 1;
    if (spanDays > MAX_ABSENCE_SPAN_DAYS) {
      return next(badRequest(`absence range cannot exceed ${MAX_ABSENCE_SPAN_DAYS} days`));
    }

    if (!isAdminActor) {
      const created = await db.teacherAbsence.create({
        data: {
          school_id: req.user!.schoolId!,
          teacher_id: teacherId,
          from_date,
          to_date,
          reason: body.reason,
          status: 'pending',
          requested_by: req.user!.sub,
        },
      });
      const requester = await db.profile.findUnique({ where: { id: teacherId }, select: { name: true } });
      await db.notification.create({
        data: {
          school_id: req.user!.schoolId!,
          title: 'Teacher absence request',
          message: `${requester?.name ?? 'A teacher'} requested leave from ${dateOnly(from_date)} to ${dateOnly(to_date)}.`,
          audience_type: 'role',
          audience_role: 'admin',
        },
      });
      return res.status(201).json(serialize(created));
    }

    const admin = await db.profile.findUnique({ where: { id: req.user!.sub }, select: { name: true } });
    const { absence, outcomes } = await withSerializableRetry(() =>
      db.$transaction(
        async (tx) => {
          const created = await tx.teacherAbsence.create({
            data: {
              school_id: req.user!.schoolId!,
              teacher_id: teacherId,
              from_date,
              to_date,
              reason: body.reason,
              status: 'approved',
              requested_by: req.user!.sub,
              reviewed_by: req.user!.sub,
              reviewed_at: new Date(),
            },
          });
          await repairAssignmentsBrokenBy(tx, teacherId, from_date, to_date);
          const results = await runSubstituteSearchForAbsence(tx, created);
          return { absence: created, outcomes: results };
        },
        { isolationLevel: Prisma.TransactionIsolationLevel.Serializable }
      )
    );

    await logAudit({
      actorType: 'admin',
      actorId: req.user!.sub,
      actorLabel: admin?.name ?? req.user!.sub,
      action: 'teacher_absence.created_approved',
      targetType: 'teacher_absence',
      targetId: absence.id,
    });
    for (const outcome of outcomes) await notifyAssignmentOutcome(outcome);

    res.status(201).json(serialize(absence));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const reviewSchema = z.object({ status: z.enum(['approved', 'rejected']) });

// Admin-only (deliberately not mirroring leaveRequests.ts's "admin OR class
// teacher" reviewer set — the person being reviewed here is a teacher
// themself, a different privilege boundary than a class teacher approving a
// student's leave).
teacherAbsencesRouter.post('/:id/review', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'attendance.substitutes'))) return next(forbidden());
    const body = reviewSchema.parse(req.body);

    const existing = await db.teacherAbsence.findUnique({ where: { id: req.params.id } });
    if (!existing || existing.school_id !== req.user!.schoolId!) return next(notFound('teacher absence not found'));
    if (existing.status !== 'pending') return next(conflict('this absence request has already been reviewed'));

    const admin = await db.profile.findUnique({ where: { id: req.user!.sub }, select: { name: true } });

    if (body.status === 'rejected') {
      const updated = await db.teacherAbsence.update({
        where: { id: existing.id },
        data: { status: 'rejected', reviewed_by: req.user!.sub, reviewed_at: new Date() },
      });
      await logAudit({
        actorType: 'admin',
        actorId: req.user!.sub,
        actorLabel: admin?.name ?? req.user!.sub,
        action: 'teacher_absence.rejected',
        targetType: 'teacher_absence',
        targetId: updated.id,
      });
      await db.notification.create({
        data: {
          school_id: req.user!.schoolId!,
          title: 'Absence request rejected',
          message: `Your leave request for ${dateOnly(updated.from_date)} to ${dateOnly(updated.to_date)} was rejected.`,
          audience_type: 'user',
          audience_user_id: updated.requested_by,
        },
      });
      return res.json(serialize(updated));
    }

    const { absence, outcomes } = await withSerializableRetry(() =>
      db.$transaction(
        async (tx) => {
          const updated = await tx.teacherAbsence.update({
            where: { id: existing.id },
            data: { status: 'approved', reviewed_by: req.user!.sub, reviewed_at: new Date() },
          });
          await repairAssignmentsBrokenBy(tx, updated.teacher_id, updated.from_date, updated.to_date);
          const results = await runSubstituteSearchForAbsence(tx, updated);
          return { absence: updated, outcomes: results };
        },
        { isolationLevel: Prisma.TransactionIsolationLevel.Serializable }
      )
    );

    await logAudit({
      actorType: 'admin',
      actorId: req.user!.sub,
      actorLabel: admin?.name ?? req.user!.sub,
      action: 'teacher_absence.approved',
      targetType: 'teacher_absence',
      targetId: absence.id,
    });
    for (const outcome of outcomes) await notifyAssignmentOutcome(outcome);

    res.json(serialize(absence));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
