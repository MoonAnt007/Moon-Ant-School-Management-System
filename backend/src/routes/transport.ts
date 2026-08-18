import { Router } from 'express';
import { db } from '../db';
import { timeOnly } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const transportRoutesRouter = Router();
transportRoutesRouter.use(requireAuth);
transportRoutesRouter.use(denyPlatformAdmin);

// Mirrors transport_routes_select (readable by anyone in-school).
transportRoutesRouter.get('/:id', async (req, res, next) => {
  try {
    const row = await db.transportRoute.findUnique({ where: { id: req.params.id } });
    if (!row || row.school_id !== req.user!.schoolId!) return next(notFound());
    res.json(row);
  } catch (err) {
    next(err);
  }
});

export const studentTransportRouter = Router();
studentTransportRouter.use(requireAuth);
studentTransportRouter.use(denyPlatformAdmin);

// Mirrors student_transport_select.
studentTransportRouter.get('/', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    if (!(isAdmin(req.user!) || (await guardianOfStudent(req.user!, studentId)))) return next(forbidden());

    const row = await db.studentTransport.findUnique({ where: { student_id: studentId } });
    if (!row) return res.json(null);
    res.json({ ...row, pickup_time: timeOnly(row.pickup_time) });
  } catch (err) {
    next(err);
  }
});
