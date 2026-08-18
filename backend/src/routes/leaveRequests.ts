import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, teachesClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const leaveRequestsRouter = Router();
leaveRequestsRouter.use(requireAuth);
leaveRequestsRouter.use(denyPlatformAdmin);

const serialize = (r: { from_date: Date; to_date: Date }) => ({
  ...r,
  from_date: dateOnly(r.from_date),
  to_date: dateOnly(r.to_date),
});

async function canSeeLeaveForStudent(user: any, studentId: string): Promise<boolean> {
  if (isAdmin(user)) return true;
  const student = await db.student.findUnique({ where: { id: studentId } });
  if (student && (await teachesClass(user, student.class_id))) return true;
  return guardianOfStudent(user, studentId);
}

// Mirrors leave_requests_select.
leaveRequestsRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.leaveRequest.findMany({
      where: { student: { school_id: req.user!.schoolId! } },
      orderBy: { created_at: 'desc' },
    });
    const visible = [];
    for (const r of rows) {
      if (await canSeeLeaveForStudent(req.user!, r.student_id)) visible.push(r);
    }
    res.json(visible.map(serialize));
  } catch (err) {
    next(err);
  }
});

const submitSchema = z.object({
  student_id: z.string().uuid(),
  from_date: z.string().min(1),
  to_date: z.string().min(1),
  reason: z.string().min(1),
});

// Mirrors leave_requests_insert: requested_by = self, must be a guardian of the student.
leaveRequestsRouter.post('/', async (req, res, next) => {
  try {
    const body = submitSchema.parse(req.body);
    if (!(await guardianOfStudent(req.user!, body.student_id))) return next(forbidden());
    const created = await db.leaveRequest.create({
      data: {
        student_id: body.student_id,
        requested_by: req.user!.sub,
        from_date: new Date(body.from_date),
        to_date: new Date(body.to_date),
        reason: body.reason,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const reviewSchema = z.object({ status: z.enum(['approved', 'rejected']) });

// Mirrors review_leave_request() RPC: admin, or a teacher of the student's class.
leaveRequestsRouter.post('/:id/review', async (req, res, next) => {
  try {
    const body = reviewSchema.parse(req.body);
    const leave = await db.leaveRequest.findUnique({ where: { id: req.params.id } });
    if (!leave) return next(notFound('leave request not found'));

    const student = await db.student.findUnique({ where: { id: leave.student_id } });
    const authorized = isAdmin(req.user!) || (student && (await teachesClass(req.user!, student.class_id)));
    if (!authorized) return next(forbidden());

    const updated = await db.leaveRequest.update({
      where: { id: req.params.id },
      data: { status: body.status, reviewed_by: req.user!.sub, reviewed_at: new Date() },
    });
    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
