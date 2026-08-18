import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isAdmin, requireAuth, teachesOrGuardianOfClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const notificationsRouter = Router();
notificationsRouter.use(requireAuth);
notificationsRouter.use(denyPlatformAdmin);

// Mirrors notifications_select exactly — note there is NO is_admin() bypass
// here in the original policy: an admin only sees 'class'-audience
// notifications for classes they themselves teach/are incharge of.
notificationsRouter.get('/', async (req, res, next) => {
  try {
    const user = req.user!;
    const rows = await db.notification.findMany({
      where: { school_id: user.schoolId! },
      orderBy: { created_at: 'desc' },
    });

    const visible = [];
    for (const n of rows) {
      let ok = false;
      if (n.audience_type === 'school') ok = true;
      else if (n.audience_type === 'role') ok = n.audience_role === user.role;
      else if (n.audience_type === 'user') ok = n.audience_user_id === user.sub;
      else if (n.audience_type === 'class' && n.audience_class_id) {
        ok = await teachesOrGuardianOfClass(user, n.audience_class_id);
      }
      if (ok) visible.push(n);
    }

    const reads = await db.notificationRead.findMany({
      where: { profile_id: user.sub, notification_id: { in: visible.map((v) => v.id) } },
    });
    const readIds = new Set(reads.map((r) => r.notification_id));
    res.json(visible.map((n) => ({ ...n, is_read: readIds.has(n.id) })));
  } catch (err) {
    next(err);
  }
});

const createSchema = z.object({
  title: z.string().min(1),
  message: z.string().min(1),
  audience_type: z.enum(['school', 'role', 'class', 'user']),
  audience_role: z.enum(['parent', 'teacher', 'admin']).nullable().optional(),
  audience_class_id: z.string().uuid().nullable().optional(),
  audience_user_id: z.string().uuid().nullable().optional(),
});

// Mirrors notifications_insert: admin, or a teacher creating a class-audience
// notification for a class they teach.
notificationsRouter.post('/', async (req, res, next) => {
  try {
    const user = req.user!;
    const body = createSchema.parse(req.body);

    if (!isAdmin(user)) {
      if (user.role !== 'teacher' || body.audience_type !== 'class' || !body.audience_class_id) return next(forbidden());
      if (!(await teachesOrGuardianOfClass(user, body.audience_class_id))) return next(forbidden());
    }

    const created = await db.notification.create({
      data: {
        school_id: user.schoolId!,
        title: body.title,
        message: body.message,
        audience_type: body.audience_type,
        audience_role: body.audience_type === 'role' ? body.audience_role ?? null : null,
        audience_class_id: body.audience_type === 'class' ? body.audience_class_id ?? null : null,
        audience_user_id: body.audience_type === 'user' ? body.audience_user_id ?? null : null,
        created_by: user.sub,
      },
    });
    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

// Mirrors notifications_delete (admin-only).
notificationsRouter.delete('/:id', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const existing = await db.notification.findUnique({ where: { id: req.params.id } });
    if (!existing || existing.school_id !== req.user!.schoolId!) return next(notFound());
    await db.notification.delete({ where: { id: req.params.id } });
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});

// Mirrors mark_notification_read() RPC.
notificationsRouter.post('/:id/read', async (req, res, next) => {
  try {
    const notification = await db.notification.findUnique({ where: { id: req.params.id } });
    if (!notification) return next(notFound());
    await db.notificationRead.upsert({
      where: { notification_id_profile_id: { notification_id: req.params.id, profile_id: req.user!.sub } },
      create: { notification_id: req.params.id, profile_id: req.user!.sub },
      update: {},
    });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});
