import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { timeOnly } from '../lib/serialize';
import { isAdmin, isAdminWithPermission, requireAuth, teachesOrGuardianOfClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const timetableSlotsRouter = Router();
timetableSlotsRouter.use(requireAuth);
timetableSlotsRouter.use(denyPlatformAdmin);

function timeToDate(hhmm: string): Date {
  const parts = hhmm.split(':');
  const hh = parts[0].padStart(2, '0');
  const mm = (parts[1] ?? '00').padStart(2, '0');
  const ss = (parts[2] ?? '00').padStart(2, '0');
  return new Date(`1970-01-01T${hh}:${mm}:${ss}Z`);
}

const serialize = (r: { start_time: Date; end_time: Date }) => ({
  ...r,
  start_time: timeOnly(r.start_time),
  end_time: timeOnly(r.end_time),
});

// Mirrors timetable_select.
timetableSlotsRouter.get('/', async (req, res, next) => {
  try {
    const classId = req.query.class_id;
    if (typeof classId !== 'string') return next(badRequest('class_id is required'));
    if (!isAdmin(req.user!) && !(await teachesOrGuardianOfClass(req.user!, classId))) return next(forbidden());

    const rows = await db.timetableSlot.findMany({ where: { class_id: classId }, orderBy: { sort_order: 'asc' } });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

const createSchema = z.object({
  class_id: z.string().uuid(),
  start_time: z.string().min(1),
  end_time: z.string().min(1),
  subject_id: z.string().uuid().nullable().optional(),
  teacher_id: z.string().uuid().nullable().optional(),
  label: z.string().nullable().optional(),
  sort_order: z.number().int(),
});

// Mirrors timetable_write (admin-only).
timetableSlotsRouter.post('/', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'academics.timetable'))) return next(forbidden());
    const body = createSchema.parse(req.body);
    const created = await db.timetableSlot.create({
      data: {
        class_id: body.class_id,
        start_time: timeToDate(body.start_time),
        end_time: timeToDate(body.end_time),
        subject_id: body.subject_id || null,
        teacher_id: body.teacher_id || null,
        label: body.label || null,
        sort_order: body.sort_order,
      },
    });
    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = z.object({
  start_time: z.string().min(1),
  end_time: z.string().min(1),
  subject_id: z.string().uuid().nullable().optional(),
  teacher_id: z.string().uuid().nullable().optional(),
  label: z.string().nullable().optional(),
});

timetableSlotsRouter.patch('/:id', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'academics.timetable'))) return next(forbidden());
    const existing = await db.timetableSlot.findUnique({ where: { id: req.params.id } });
    if (!existing) return next(notFound());

    const body = updateSchema.parse(req.body);
    const updated = await db.timetableSlot.update({
      where: { id: req.params.id },
      data: {
        start_time: timeToDate(body.start_time),
        end_time: timeToDate(body.end_time),
        subject_id: body.subject_id || null,
        teacher_id: body.teacher_id || null,
        label: body.label || null,
      },
    });
    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

timetableSlotsRouter.delete('/:id', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'academics.timetable'))) return next(forbidden());
    await db.timetableSlot.delete({ where: { id: req.params.id } });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});
