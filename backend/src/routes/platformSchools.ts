import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { requireAuth, requireSuperAdmin } from '../lib/authz';
import { logAudit, platformAdminLabel } from '../lib/audit';
import { badRequest, conflict, notFound } from '../lib/errors';

// Super-Admin-only school management. Deliberately returns only
// school-level columns — never students/parents/staff — matching the
// "Super Admin sees School A / Admin A / Active, not Students / Parents /
// Teachers / Attendance / Marks" requirement.
export const platformSchoolsRouter = Router();
platformSchoolsRouter.use(requireAuth);
platformSchoolsRouter.use(requireSuperAdmin);

function slugify(name: string): string {
  return name
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/(^-|-$)/g, '');
}

platformSchoolsRouter.get('/', async (_req, res, next) => {
  try {
    const schools = await db.school.findMany({
      orderBy: { name: 'asc' },
      include: { _count: { select: { profiles: { where: { role: 'admin' } } } } },
    });
    res.json(
      schools.map((s) => ({
        id: s.id,
        name: s.name,
        slug: s.slug,
        code: s.code,
        email: s.email,
        phone: s.phone,
        address: s.address,
        city: s.city,
        state: s.state,
        country: s.country,
        website: s.website,
        logo_url: s.logo_url,
        academic_year: s.academic_year,
        status: s.status,
        admin_count: s._count.profiles,
        created_at: s.created_at,
        updated_at: s.updated_at,
      })),
    );
  } catch (err) {
    next(err);
  }
});

platformSchoolsRouter.get('/:id', async (req, res, next) => {
  try {
    const school = await db.school.findUnique({ where: { id: req.params.id } });
    if (!school) return next(notFound());
    res.json(school);
  } catch (err) {
    next(err);
  }
});

const schoolSchema = z.object({
  name: z.string().min(1),
  code: z.string().min(1).nullable().optional(),
  email: z.string().email().nullable().optional(),
  phone: z.string().nullable().optional(),
  address: z.string().nullable().optional(),
  city: z.string().nullable().optional(),
  state: z.string().nullable().optional(),
  country: z.string().nullable().optional(),
  website: z.string().nullable().optional(),
  logo_url: z.string().nullable().optional(),
  academic_year: z.string().nullable().optional(),
});

platformSchoolsRouter.post('/', async (req, res, next) => {
  try {
    const body = schoolSchema.parse(req.body);
    const slug = slugify(body.name);

    const existing = await db.school.findFirst({
      where: { OR: [{ slug }, ...(body.code ? [{ code: body.code }] : [])] },
    });
    if (existing) return next(conflict('a school with this name or code already exists'));

    const created = await db.school.create({
      data: {
        name: body.name,
        slug,
        code: body.code || null,
        email: body.email || null,
        phone: body.phone || null,
        address: body.address || null,
        city: body.city || null,
        state: body.state || null,
        country: body.country || null,
        website: body.website || null,
        logo_url: body.logo_url || null,
        academic_year: body.academic_year || null,
      },
    });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'school.created',
      targetType: 'school',
      targetId: created.id,
      targetLabel: created.name,
    });

    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = schoolSchema.partial();

platformSchoolsRouter.patch('/:id', async (req, res, next) => {
  try {
    const existing = await db.school.findUnique({ where: { id: req.params.id } });
    if (!existing) return next(notFound());

    const body = updateSchema.parse(req.body);
    if (body.code) {
      const conflicting = await db.school.findFirst({ where: { code: body.code, id: { not: req.params.id } } });
      if (conflicting) return next(conflict('a school with this code already exists'));
    }

    const updated = await db.school.update({ where: { id: req.params.id }, data: body });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'school.updated',
      targetType: 'school',
      targetId: updated.id,
      targetLabel: updated.name,
    });

    res.json(updated);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const statusSchema = z.object({ status: z.enum(['active', 'inactive', 'suspended']) });

platformSchoolsRouter.post('/:id/status', async (req, res, next) => {
  try {
    const existing = await db.school.findUnique({ where: { id: req.params.id } });
    if (!existing) return next(notFound());

    const body = statusSchema.parse(req.body);
    const updated = await db.school.update({ where: { id: req.params.id }, data: { status: body.status } });

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: `school.${body.status === 'active' ? 'activated' : body.status === 'inactive' ? 'deactivated' : 'suspended'}`,
      targetType: 'school',
      targetId: updated.id,
      targetLabel: updated.name,
    });

    res.json(updated);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
