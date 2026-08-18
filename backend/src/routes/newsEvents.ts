import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdmin, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden } from '../lib/errors';

export const newsEventsRouter = Router();
newsEventsRouter.use(requireAuth);
newsEventsRouter.use(denyPlatformAdmin);

const serialize = (r: { event_date: Date }) => ({ ...r, event_date: dateOnly(r.event_date) });

// Mirrors news_events_select.
newsEventsRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.newsEvent.findMany({
      where: { school_id: req.user!.schoolId! },
      orderBy: { event_date: 'desc' },
    });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

const schema = z.object({
  title: z.string().min(1),
  event_date: z.string().min(1),
  category: z.enum(['news', 'event']),
  description: z.string().nullable().optional(),
});

// Mirrors news_events_write (admin-only).
newsEventsRouter.post('/', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const body = schema.parse(req.body);
    const created = await db.newsEvent.create({
      data: {
        school_id: req.user!.schoolId!,
        title: body.title,
        event_date: new Date(body.event_date),
        category: body.category,
        description: body.description || null,
        created_by: req.user!.sub,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
