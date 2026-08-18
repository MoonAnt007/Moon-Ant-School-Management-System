import { Router } from 'express';
import { db } from '../db';
import { num } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, teachesClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const marksRouter = Router();
marksRouter.use(requireAuth);
marksRouter.use(denyPlatformAdmin);

const serialize = (r: { marks_obtained: any; total_marks: any }) => ({
  ...r,
  marks_obtained: num(r.marks_obtained),
  total_marks: num(r.total_marks),
});

// Mirrors marks_select, checked once against the requested student's class
// (teaches_class(e.class_id) in the original policy is per-exam, but every
// exam a student has marks in is for that student's own class).
marksRouter.get('/', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    const student = await db.student.findUnique({ where: { id: studentId } });
    if (!student) return next(notFound());

    const authorized =
      isAdmin(req.user!) || (await teachesClass(req.user!, student.class_id)) || (await guardianOfStudent(req.user!, studentId));
    if (!authorized) return next(forbidden());

    const rows = await db.mark.findMany({ where: { student_id: studentId }, orderBy: { created_at: 'asc' } });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});
