import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdmin, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden } from '../lib/errors';

export const calendarEventsRouter = Router();
calendarEventsRouter.use(requireAuth);
calendarEventsRouter.use(denyPlatformAdmin);

const serialize = (r: { event_date: Date }) => ({ ...r, event_date: dateOnly(r.event_date) });

// Mirrors calendar_events_select.
calendarEventsRouter.get('/', async (req, res, next) => {
  try {
    const rows = await db.calendarEvent.findMany({
      where: { school_id: req.user!.schoolId! },
      orderBy: { event_date: 'asc' },
    });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

const schema = z.object({
  title: z.string().min(1),
  event_date: z.string().min(1),
  type: z.enum(['holiday', 'exam', 'event']),
  description: z.string().nullable().optional(),
});

// Mirrors calendar_events_write (admin-only).
calendarEventsRouter.post('/', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const body = schema.parse(req.body);
    const created = await db.calendarEvent.create({
      data: {
        school_id: req.user!.schoolId!,
        title: body.title,
        event_date: new Date(body.event_date),
        type: body.type,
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
