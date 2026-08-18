import { Router } from 'express';
import { db } from '../db';
import { requireAuth, denyPlatformAdmin } from '../lib/authz';
import { forbidden, notFound } from '../lib/errors';

export const schoolsRouter = Router();
schoolsRouter.use(requireAuth);
schoolsRouter.use(denyPlatformAdmin);

// Mirrors schools_select: any authenticated user may read their own school row.
schoolsRouter.get('/:id', async (req, res, next) => {
  try {
    if (req.params.id !== req.user!.schoolId!) return next(forbidden());
    const school = await db.school.findUnique({ where: { id: req.params.id } });
    if (!school) return next(notFound());
    res.json(school);
  } catch (err) {
    next(err);
  }
});
