import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isAdminWithPermission, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden } from '../lib/errors';

export const teacherClassSubjectsRouter = Router();
teacherClassSubjectsRouter.use(requireAuth);
teacherClassSubjectsRouter.use(denyPlatformAdmin);

const grantSchema = z.object({
  teacher_id: z.string().uuid(),
  class_id: z.string().uuid(),
  subject_id: z.string().uuid(),
});

// Mirrors tcs_write (admin-only) — RosterRepository.grantTeachingAssignment.
teacherClassSubjectsRouter.post('/', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'staff.edit'))) return next(forbidden());
    const body = grantSchema.parse(req.body);
    const row = await db.teacherClassSubject.upsert({
      where: { teacher_id_class_id_subject_id: body },
      create: body,
      update: {},
    });
    res.status(201).json(row);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
