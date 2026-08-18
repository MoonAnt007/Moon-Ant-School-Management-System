import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { AuthUser, isAdmin, isAdminWithPermission, requireAuth, scopedClassIds, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const profilesRouter = Router();
profilesRouter.use(requireAuth);
profilesRouter.use(denyPlatformAdmin);

type ProfileRow = { id: string; role: string; school_id: string };

// Direct port of the profiles_select policy (supabase/schema.sql section 18).
async function canViewProfile(user: AuthUser, target: ProfileRow): Promise<boolean> {
  if (target.id === user.sub) return true;
  if (target.school_id !== user.schoolId) return false;
  if (isAdmin(user)) return true;

  if (user.role === 'teacher') {
    if (target.role === 'teacher' || target.role === 'admin') return true;
    const classIds = await scopedClassIds(user);
    if (classIds === 'all' || classIds.length === 0) return classIds === 'all';
    const link = await db.studentGuardian.findFirst({
      where: { guardian_id: target.id, student: { class_id: { in: classIds } } },
    });
    return Boolean(link);
  }
  if (user.role === 'parent') {
    return target.role === 'teacher' || target.role === 'admin';
  }
  return false;
}

profilesRouter.get('/me', async (req, res, next) => {
  try {
    const profile = await db.profile.findUnique({ where: { id: req.user!.sub } });
    if (!profile) return next(notFound());
    res.json(profile);
  } catch (err) {
    next(err);
  }
});

profilesRouter.get('/', async (req, res, next) => {
  try {
    const { role, is_active } = req.query;
    const rows = await db.profile.findMany({
      where: {
        school_id: req.user!.schoolId!,
        ...(typeof role === 'string' ? { role: role as any } : {}),
        ...(typeof is_active === 'string' ? { is_active: is_active === 'true' } : {}),
      },
      orderBy: { name: 'asc' },
    });
    const visible = [];
    for (const row of rows) {
      if (await canViewProfile(req.user!, row)) visible.push(row);
    }
    res.json(visible);
  } catch (err) {
    next(err);
  }
});

profilesRouter.get('/:id', async (req, res, next) => {
  try {
    const profile = await db.profile.findUnique({ where: { id: req.params.id } });
    if (!profile) return next(notFound());
    if (!(await canViewProfile(req.user!, profile))) return next(forbidden());
    res.json(profile);
  } catch (err) {
    next(err);
  }
});

const updateProfileSchema = z.object({
  name: z.string().min(1).optional(),
  phone: z.string().min(1).optional(),
  contact_email: z.string().nullable().optional(),
  designation: z.string().nullable().optional(),
  subject_id: z.string().uuid().nullable().optional(),
  is_active: z.boolean().optional(),
});

// Mirrors profiles_update_admin: admin-only, same school. A teacher target
// is gated by staff.edit, a parent target by parents.edit (spec section 7)
// — admin-editing-admin is left as plain admin-only, outside that taxonomy.
profilesRouter.patch('/:id', async (req, res, next) => {
  try {
    if (!isAdmin(req.user!)) return next(forbidden());
    const target = await db.profile.findUnique({ where: { id: req.params.id } });
    if (!target || target.school_id !== req.user!.schoolId!) return next(notFound());

    const permissionKey = target.role === 'teacher' ? 'staff.edit' : target.role === 'parent' ? 'parents.edit' : null;
    if (permissionKey && !(await isAdminWithPermission(req.user!, permissionKey))) return next(forbidden());

    const body = updateProfileSchema.parse(req.body);
    const updated = await db.profile.update({ where: { id: req.params.id }, data: body });
    res.json(updated);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
