import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isAdmin, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const bannersRouter = Router();
bannersRouter.use(requireAuth);
bannersRouter.use(denyPlatformAdmin);

// Mirrors banners_select.
bannersRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.banner.findMany({
      where: { school_id: req.user!.schoolId!, is_active: true },
      orderBy: { sort_order: 'asc' },
    });
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

const bannerSchema = z.object({
  title: z.string().min(1),
  description: z.string().nullable().optional(),
  gradient_start_hex: z.string().nullable().optional(),
  gradient_end_hex: z.string().nullable().optional(),
  sort_order: z.number().int().optional(),
});

// Mirrors banners_write (admin-only).
bannersRouter.post('/', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const body = bannerSchema.parse(req.body);
    const created = await db.banner.create({ data: { school_id: req.user!.schoolId!, ...body } });
    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = z.object({
  title: z.string().min(1).optional(),
  description: z.string().nullable().optional(),
  gradient_start_hex: z.string().nullable().optional(),
  gradient_end_hex: z.string().nullable().optional(),
  sort_order: z.number().int().optional(),
  is_active: z.boolean().optional(),
});

// Mirrors banners_write (admin-only) — used to edit a poster's details or
// soft-delete it (is_active: false) so it drops off the home page carousel.
bannersRouter.patch('/:id', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const body = updateSchema.parse(req.body);
    const banner = await db.banner.findUnique({ where: { id: req.params.id } });
    if (!banner || banner.school_id !== req.user!.schoolId!) return next(notFound());

    const updated = await db.banner.update({ where: { id: req.params.id }, data: body });
    res.json(updated);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
