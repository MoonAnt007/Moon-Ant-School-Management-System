import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, scopedClassIds, teachesClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const homeworkRouter = Router();
homeworkRouter.use(requireAuth);
homeworkRouter.use(denyPlatformAdmin);

const serialize = (r: { due_date: Date }) => ({ ...r, due_date: dateOnly(r.due_date) });

// Mirrors homework_select.
homeworkRouter.get('/', async (req, res, next) => {
  try {
    const classIds = await scopedClassIds(req.user!);
    const rows = await db.homework.findMany({
      where: classIds === 'all' ? {} : { class_id: { in: classIds } },
      orderBy: { due_date: 'desc' },
    });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

// Mirrors homework_completions_select, scoped to one student (used by a
// parent to resolve their own child's completion state).
homeworkRouter.get('/completions', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    const student = await db.student.findUnique({ where: { id: studentId } });
    if (!student) return next(notFound());

    const authorized =
      isAdmin(req.user!) || (await teachesClass(req.user!, student.class_id)) || (await guardianOfStudent(req.user!, studentId));
    if (!authorized) return next(forbidden());

    const rows = await db.homeworkCompletion.findMany({ where: { student_id: studentId } });
    res.json(rows.map((r) => ({ homework_id: r.homework_id, is_completed: r.is_completed })));
  } catch (err) {
    next(err);
  }
});

const createSchema = z.object({
  class_id: z.string().uuid(),
  subject_id: z.string().uuid().nullable().optional(),
  due_date: z.string().min(1),
  description: z.string().min(1),
});

// Mirrors homework_write: admin, or a teacher for a class they teach
// (assigned_by forced to self).
homeworkRouter.post('/', async (req, res, next) => {
  try {
    const user = req.user!;
    const body = createSchema.parse(req.body);
    const authorized = isAdmin(user) || (user.role === 'teacher' && (await teachesClass(user, body.class_id)));
    if (!authorized) return next(forbidden());

    const created = await db.homework.create({
      data: {
        class_id: body.class_id,
        subject_id: body.subject_id || null,
        assigned_by: user.sub,
        due_date: new Date(body.due_date),
        description: body.description,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const completionSchema = z.object({ is_completed: z.boolean() });

// Mirrors homework_completions_update (column-restricted to is_completed/completed_at).
homeworkRouter.patch('/:homeworkId/completions/:studentId', async (req, res, next) => {
  try {
    const { homeworkId, studentId } = req.params;
    const hw = await db.homework.findUnique({ where: { id: homeworkId } });
    if (!hw) return next(notFound());

    const authorized =
      isAdmin(req.user!) || (await teachesClass(req.user!, hw.class_id)) || (await guardianOfStudent(req.user!, studentId));
    if (!authorized) return next(forbidden());

    const body = completionSchema.parse(req.body);
    await db.homeworkCompletion.update({
      where: { homework_id_student_id: { homework_id: homeworkId, student_id: studentId } },
      data: { is_completed: body.is_completed, completed_at: body.is_completed ? new Date() : null },
    });
    res.json({ ok: true });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
