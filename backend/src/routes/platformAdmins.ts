import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { db } from '../db';
import { normalizePhone, PERMISSION_KEYS, requireAuth, requireSuperAdmin } from '../lib/authz';
import { logAudit, platformAdminLabel } from '../lib/audit';
import { badRequest, conflict, notFound } from '../lib/errors';

// Super-Admin-only management of Admin accounts (across every school). This
// never touches Student/Parent/Staff-of-a-school data — it only ever reads
// or writes `profiles` rows where role = 'admin'.
export const platformAdminsRouter = Router();
platformAdminsRouter.use(requireAuth);
platformAdminsRouter.use(requireSuperAdmin);

function serialize(p: {
  id: string;
  name: string;
  phone: string;
  contact_email: string | null;
  school_id: string;
  is_active: boolean;
  admin_status: string | null;
  permissions: unknown;
  created_at: Date;
  updated_at: Date;
  school: { name: string };
}) {
  return {
    id: p.id,
    name: p.name,
    phone: p.phone,
    email: p.contact_email,
    school_id: p.school_id,
    school_name: p.school.name,
    is_active: p.is_active,
    status: p.admin_status ?? (p.is_active ? 'active' : 'inactive'),
    permissions: p.permissions,
    created_at: p.created_at,
    updated_at: p.updated_at,
  };
}

platformAdminsRouter.get('/', async (req, res, next) => {
  try {
    const { school_id, status } = req.query;
    const admins = await db.profile.findMany({
      where: {
        role: 'admin',
        ...(typeof school_id === 'string' ? { school_id } : {}),
        ...(typeof status === 'string' ? { admin_status: status as any } : {}),
      },
      include: { school: { select: { name: true } } },
      orderBy: { name: 'asc' },
    });
    res.json(admins.map(serialize));
  } catch (err) {
    next(err);
  }
});

platformAdminsRouter.get('/:id', async (req, res, next) => {
  try {
    const admin = await db.profile.findFirst({
      where: { id: req.params.id, role: 'admin' },
      include: { school: { select: { name: true } } },
    });
    if (!admin) return next(notFound());
    res.json(serialize(admin));
  } catch (err) {
    next(err);
  }
});

const createSchema = z.object({
  name: z.string().min(1),
  phone: z.string().min(1),
  password: z.string().min(6),
  school_id: z.string().uuid(),
  contact_email: z.string().email().nullable().optional(),
  designation: z.string().nullable().optional(),
});

platformAdminsRouter.post('/', async (req, res, next) => {
  try {
    const body = createSchema.parse(req.body);
    const phone = normalizePhone(body.phone);
    if (phone.length !== 10) return next(badRequest('phone must contain 10 digits'));

    const school = await db.school.findUnique({ where: { id: body.school_id } });
    if (!school) return next(badRequest('unknown school_id'));

    const existing = await db.profile.findFirst({ where: { school_id: body.school_id, phone } });
    if (existing) return next(conflict('phone already registered in this school'));

    const password_hash = await bcrypt.hash(body.password, 10);
    const created = await db.profile.create({
      data: {
        school_id: body.school_id,
        role: 'admin',
        name: body.name.trim(),
        phone,
        password_hash,
        contact_email: body.contact_email?.trim() || null,
        designation: body.designation?.trim() || null,
        admin_status: 'active',
      },
      include: { school: { select: { name: true } } },
    });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.created',
      targetType: 'admin',
      targetId: created.id,
      targetLabel: created.name,
      metadata: { school_id: school.id, school_name: school.name },
    });

    res.status(201).json(serialize(created));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = z.object({
  name: z.string().min(1).optional(),
  phone: z.string().min(1).optional(),
  contact_email: z.string().email().nullable().optional(),
  designation: z.string().nullable().optional(),
});

async function loadAdmin(id: string) {
  return db.profile.findFirst({ where: { id, role: 'admin' } });
}

platformAdminsRouter.patch('/:id', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    const body = updateSchema.parse(req.body);
    const phone = body.phone !== undefined ? normalizePhone(body.phone) : undefined;
    if (phone !== undefined) {
      const conflicting = await db.profile.findFirst({
        where: { school_id: existing.school_id, phone, id: { not: existing.id } },
      });
      if (conflicting) return next(conflict('phone already registered in this school'));
    }

    const updated = await db.profile.update({
      where: { id: req.params.id },
      data: { ...body, phone },
      include: { school: { select: { name: true } } },
    });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.updated',
      targetType: 'admin',
      targetId: updated.id,
      targetLabel: updated.name,
    });

    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

platformAdminsRouter.delete('/:id', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    await db.profile.delete({ where: { id: req.params.id } });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.deleted',
      targetType: 'admin',
      targetId: existing.id,
      targetLabel: existing.name,
    });

    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

const statusSchema = z.object({ status: z.enum(['active', 'inactive', 'suspended']) });

// Covers activate/deactivate/suspend/reactivate: all four are just this
// admin_status transition, with is_active kept in lockstep since /auth/login
// already gates on is_active for every role.
platformAdminsRouter.post('/:id/status', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    const body = statusSchema.parse(req.body);
    const updated = await db.profile.update({
      where: { id: req.params.id },
      data: { admin_status: body.status, is_active: body.status === 'active' },
      include: { school: { select: { name: true } } },
    });

    const actionByStatus: Record<string, string> = {
      active: existing.admin_status === 'suspended' ? 'admin.reactivated' : 'admin.activated',
      inactive: 'admin.deactivated',
      suspended: 'admin.suspended',
    };

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: actionByStatus[body.status],
      targetType: 'admin',
      targetId: updated.id,
      targetLabel: updated.name,
    });

    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const passwordSchema = z.object({ newPassword: z.string().min(6) });

platformAdminsRouter.patch('/:id/password', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    const body = passwordSchema.parse(req.body);
    const password_hash = await bcrypt.hash(body.newPassword, 10);
    await db.profile.update({ where: { id: req.params.id }, data: { password_hash } });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.password_reset',
      targetType: 'admin',
      targetId: existing.id,
      targetLabel: existing.name,
    });

    res.json({ ok: true });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const schoolReassignSchema = z.object({ school_id: z.string().uuid() });

platformAdminsRouter.patch('/:id/school', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    const body = schoolReassignSchema.parse(req.body);
    const school = await db.school.findUnique({ where: { id: body.school_id } });
    if (!school) return next(badRequest('unknown school_id'));

    const conflicting = await db.profile.findFirst({ where: { school_id: body.school_id, phone: existing.phone } });
    if (conflicting) return next(conflict('this admin\'s phone is already registered in the target school'));

    const updated = await db.profile.update({
      where: { id: req.params.id },
      data: { school_id: body.school_id },
      include: { school: { select: { name: true } } },
    });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.school_reassigned',
      targetType: 'admin',
      targetId: updated.id,
      targetLabel: updated.name,
      metadata: { school_id: school.id, school_name: school.name },
    });

    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

// z.record with a finite (enum) key schema requires every key to be present
// in zod v4 — but a Super Admin should be able to send just the flags
// they're changing, so this validates against a plain string-keyed record
// instead and checks membership in PERMISSION_KEYS by hand.
const permissionsSchema = z.object({
  permissions: z
    .record(z.string(), z.boolean())
    .nullable()
    .refine(
      (obj) => obj === null || Object.keys(obj).every((k) => (PERMISSION_KEYS as readonly string[]).includes(k)),
      { message: 'unknown permission key' },
    ),
});

platformAdminsRouter.patch('/:id/permissions', async (req, res, next) => {
  try {
    const existing = await loadAdmin(req.params.id);
    if (!existing) return next(notFound());

    const body = permissionsSchema.parse(req.body);
    // null clears back to "every permission granted" (matches every
    // pre-existing admin's default) — Prisma.DbNull sets the column to SQL
    // NULL rather than the JSON literal `null`.
    const updated = await db.profile.update({
      where: { id: req.params.id },
      data: { permissions: body.permissions === null ? Prisma.DbNull : body.permissions },
      include: { school: { select: { name: true } } },
    });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'admin.permissions_changed',
      targetType: 'admin',
      targetId: updated.id,
      targetLabel: updated.name,
      metadata: { permissions: body.permissions },
    });

    res.json(serialize(updated));
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
