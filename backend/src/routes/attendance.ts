import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly } from '../lib/serialize';
import { isAdminWithPermission, requireAuth, teachesClass, isActiveSubstituteFor, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden } from '../lib/errors';

export const attendanceRouter = Router();
attendanceRouter.use(requireAuth);
attendanceRouter.use(denyPlatformAdmin);

function today(): string {
  return new Date().toISOString().slice(0, 10);
}

// Mirrors attendance_select, scoped to one class + date (matches
// AcademicsRepository.fetchTodayAttendance).
attendanceRouter.get('/', async (req, res, next) => {
  try {
    const classId = req.query.class_id;
    if (typeof classId !== 'string') return next(badRequest('class_id is required'));
    const date = typeof req.query.date === 'string' ? req.query.date : today();
    const authorized =
      (await isAdminWithPermission(req.user!, 'attendance.view')) ||
      (await teachesClass(req.user!, classId)) ||
      (req.user!.role === 'teacher' && (await isActiveSubstituteFor(req.user!, classId, new Date(date))));
    if (!authorized) return next(forbidden());
    const rows = await db.attendanceRecord.findMany({
      where: { class_id: classId, attendance_date: new Date(date) },
      select: { student_id: true, status: true },
    });
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

const setSchema = z.object({
  student_id: z.string().uuid(),
  class_id: z.string().uuid(),
  status: z.enum(['present', 'absent']),
  attendance_date: z.string().optional(),
});

// Mirrors attendance_write: admin, or the teacher of this class (marked_by
// forced to self). Upserts on (student_id, attendance_date).
attendanceRouter.put('/', async (req, res, next) => {
  try {
    const body = setSchema.parse(req.body);
    const attendance_date = new Date(body.attendance_date || today());
    const authorized =
      (await isAdminWithPermission(req.user!, 'attendance.manage')) ||
      (req.user!.role === 'teacher' &&
        ((await teachesClass(req.user!, body.class_id)) ||
          (await isActiveSubstituteFor(req.user!, body.class_id, attendance_date))));
    if (!authorized) return next(forbidden());
    const row = await db.attendanceRecord.upsert({
      where: { student_id_attendance_date: { student_id: body.student_id, attendance_date } },
      create: {
        student_id: body.student_id,
        class_id: body.class_id,
        attendance_date,
        status: body.status,
        marked_by: req.user!.sub,
      },
      update: { status: body.status, marked_by: req.user!.sub },
    });
    res.json({ ...row, attendance_date: dateOnly(row.attendance_date) });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
