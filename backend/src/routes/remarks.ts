import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, teachesClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const remarksRouter = Router();
remarksRouter.use(requireAuth);
remarksRouter.use(denyPlatformAdmin);

const serialize = (r: { remark_date: Date }) => ({ ...r, remark_date: dateOnly(r.remark_date) });

async function canSeeStudentRemark(user: any, studentId: string): Promise<boolean> {
  if (isAdmin(user)) return true;
  const student = await db.student.findUnique({ where: { id: studentId } });
  if (student && (await teachesClass(user, student.class_id))) return true;
  return guardianOfStudent(user, studentId);
}

// Mirrors remarks_select.
remarksRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.remark.findMany({
      where: { student: { school_id: req.user!.schoolId! } },
      orderBy: { remark_date: 'desc' },
    });
    const visible = [];
    for (const r of rows) {
      if (await canSeeStudentRemark(req.user!, r.student_id)) visible.push(r);
    }
    res.json(visible.map(serialize));
  } catch (err) {
    next(err);
  }
});

const createSchema = z.object({
  student_id: z.string().uuid(),
  remark: z.string().min(1),
  type: z.enum(['positive', 'needs_improvement']),
});

// Mirrors remarks_write: admin, or the teacher of the student's class
// (teacher_id forced to self).
remarksRouter.post('/', async (req, res, next) => {
  try {
    const body = createSchema.parse(req.body);
    const student = await db.student.findUnique({ where: { id: body.student_id } });
    if (!student) return next(notFound());

    const authorized = isAdmin(req.user!) || (await teachesClass(req.user!, student.class_id));
    if (!authorized) return next(forbidden());

    const created = await db.remark.create({
      data: {
        student_id: body.student_id,
        teacher_id: req.user!.sub,
        remark: body.remark,
        type: body.type,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
