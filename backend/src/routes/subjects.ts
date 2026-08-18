import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isAdminWithPermission, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden } from '../lib/errors';

export const subjectsRouter = Router();
subjectsRouter.use(requireAuth);
subjectsRouter.use(denyPlatformAdmin);

// Mirrors subjects_select: readable by anyone in-school.
subjectsRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.subject.findMany({ where: { school_id: req.user!.schoolId! }, orderBy: { name: 'asc' } });
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

const resolveSchema = z.object({ name: z.string().min(1) });

// Finds a subject by case-insensitive name, or creates one (admin-only
// create, matching subjects_write) — mirrors RosterRepository.resolveOrCreateSubject.
subjectsRouter.post('/resolve', async (req, res, next) => {
  try {
    const body = resolveSchema.parse(req.body);
    const trimmed = body.name.trim();
    const existing = await db.subject.findFirst({
      where: { school_id: req.user!.schoolId!, name: { equals: trimmed, mode: 'insensitive' } },
    });
    if (existing) return res.json(existing);

    if (!(await isAdminWithPermission(req.user!, 'academics.subjects'))) return next(forbidden());
    const created = await db.subject.create({ data: { school_id: req.user!.schoolId!, name: trimmed } });
    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
