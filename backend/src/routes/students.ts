import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdminWithPermission, requireAuth, scopedStudentIds, denyPlatformAdmin } from '../lib/authz';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors';

export const studentsRouter = Router();
studentsRouter.use(requireAuth);
studentsRouter.use(denyPlatformAdmin);

function serialize(s: { dob: Date | null }) {
  return { ...s, dob: dateOnly(s.dob) };
}

// Mirrors students_select.
studentsRouter.get('/', async (req, res, next) => {
  try {
    const ids = await scopedStudentIds(req.user!);
    const rows = await db.student.findMany({
      where: {
        school_id: req.user!.schoolId!,
        is_active: true,
        ...(ids === 'all' ? {} : { id: { in: ids } }),
      },
      orderBy: { name: 'asc' },
    });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

const studentSchema = z.object({
  class_id: z.string().uuid(),
  name: z.string().min(1),
  roll_no: z.string().min(1),
  reg_no: z.string().min(1),
  father_name: z.string().nullable().optional(),
  mother_name: z.string().nullable().optional(),
  dob: z.string().nullable().optional(),
  address: z.string().nullable().optional(),
  father_phone: z.string().nullable().optional(),
});

// Mirrors students_write (admin), extended to also allow the class-incharge
// teacher of the target class — checked here, not just hidden in the UI, so
// a teacher can't bypass it by editing the class_id in the request.
studentsRouter.post('/', async (req, res, next) => {
  try {
    const body = studentSchema.parse(req.body);

    let authorized = await isAdminWithPermission(req.user!, 'students.create');
    if (!authorized && req.user!.role === 'teacher') {
      const klass = await db.class.findFirst({
        where: { id: body.class_id, school_id: req.user!.schoolId!, incharge_teacher_id: req.user!.sub },
      });
      authorized = Boolean(klass);
    }
    if (!authorized) return next(forbidden('You are not authorized to add students to this class.'));

    const conflicting = await db.student.findFirst({
      where: {
        OR: [
          { school_id: req.user!.schoolId!, reg_no: body.reg_no },
          { class_id: body.class_id, roll_no: body.roll_no },
        ],
      },
    });
    if (conflicting) return next(conflict('A student with this registration number or roll number already exists.'));

    const created = await db.student.create({
      data: {
        school_id: req.user!.schoolId!,
        class_id: body.class_id,
        name: body.name,
        roll_no: body.roll_no,
        reg_no: body.reg_no,
        father_name: body.father_name || null,
        mother_name: body.mother_name || null,
        dob: body.dob ? new Date(body.dob) : null,
        address: body.address || null,
        father_phone: body.father_phone || null,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = studentSchema.partial().extend({ is_active: z.boolean().optional() });

// Mirrors students_write (admin-only) — also used for the soft-delete
// (`is_active: false`) that RosterRepository.deleteStudent performs.
studentsRouter.patch('/:id', async (req, res, next) => {
  try {
    // req.body.is_active === false is the soft-delete path RosterRepository
    // uses, so it's gated by students.delete rather than students.edit.
    const permissionKey = req.body?.is_active === false ? 'students.delete' : 'students.edit';
    if (!(await isAdminWithPermission(req.user!, permissionKey))) return next(forbidden());
    const existing = await db.student.findUnique({ where: { id: req.params.id } });
    if (!existing || existing.school_id !== req.user!.schoolId!) return next(notFound());

    const body = updateSchema.parse(req.body);
    const updated = await db.student.update({
      where: { id: req.params.id },
      data: {
        ...body,
        dob: body.dob !== undefined ? (body.dob ? new Date(body.dob) : null) : undefined,
      },
    });
    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
