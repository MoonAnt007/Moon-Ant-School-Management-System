import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { db } from '../db';
import { signToken } from '../lib/jwt';
import { isSuperAdmin, normalizePhone, requireAuth } from '../lib/authz';
import { logAudit } from '../lib/audit';
import { badRequest, unauthorized } from '../lib/errors';

export const authRouter = Router();

const loginSchema = z.object({
  schoolSlug: z.string().min(1),
  phone: z.string().min(1),
  password: z.string().min(1),
});

// Mirrors resolve_login_email() + signInWithPassword(): always a generic
// failure for "no such phone", "wrong school" and "wrong password" alike, so
// a failed login can never be used to enumerate registered phone numbers.
authRouter.post('/login', async (req, res, next) => {
  try {
    const body = loginSchema.parse(req.body);
    const phone = normalizePhone(body.phone);

    // A Super Admin isn't tied to any one school, so it's looked up first,
    // ignoring schoolSlug entirely — the same phone+password can log in
    // from any school's app build. Falls through to the normal school-
    // scoped profile lookup below when no platform admin matches.
    const platformAdmin = await db.platformAdmin.findFirst({ where: { phone, is_active: true } });
    if (platformAdmin) {
      const passwordOk = await bcrypt.compare(body.password, platformAdmin.password_hash);
      if (!passwordOk) return next(unauthorized('invalid credentials'));

      await db.platformAdmin.update({ where: { id: platformAdmin.id }, data: { last_login_at: new Date() } });
      await logAudit({
        actorType: 'platform_admin',
        actorId: platformAdmin.id,
        actorLabel: platformAdmin.name,
        action: 'super_admin.login',
      });

      const token = signToken({ sub: platformAdmin.id, role: 'super_admin' });
      return res.json({
        token,
        profile: {
          id: platformAdmin.id,
          name: platformAdmin.name,
          phone: platformAdmin.phone,
          role: 'super_admin',
          contact_email: platformAdmin.email,
          designation: null,
          school_id: null,
        },
        school_name: '',
      });
    }

    // schoolSlug is really "whatever school identifier the client sent" —
    // the login screen's free-text "School Name" field, matched against
    // slug, code, or a case-insensitive name so a newly Super-Admin-created
    // school (with its own slug the app was never built with) still works.
    let profile = await db.profile.findFirst({
      where: {
        phone,
        is_active: true,
        school: {
          OR: [
            { slug: body.schoolSlug },
            { code: body.schoolSlug },
            { name: { equals: body.schoolSlug, mode: 'insensitive' } },
          ],
        },
      },
      include: { school: true },
    });

    // Fallback: the School Name field is easy to leave at a stale/default
    // value (e.g. a different school's name than the one this phone
    // actually belongs to). If the scoped lookup above found nothing, but
    // this phone number is unambiguous across every school, log in with
    // that account instead of failing on what's effectively a UI mismatch
    // rather than wrong credentials. Only a real collision (two different
    // schools each having an active account on this exact phone) still
    // requires the correct school name.
    if (!profile) {
      const candidates = await db.profile.findMany({ where: { phone, is_active: true }, include: { school: true } });
      if (candidates.length === 1) profile = candidates[0];
    }

    if (!profile) return next(unauthorized('invalid credentials'));

    const passwordOk = await bcrypt.compare(body.password, profile.password_hash);
    if (!passwordOk) return next(unauthorized('invalid credentials'));

    if (profile.role === 'admin') {
      await logAudit({
        actorType: 'admin',
        actorId: profile.id,
        actorLabel: profile.name,
        action: 'admin.login',
      });
    }

    const token = signToken({ sub: profile.id, role: profile.role, schoolId: profile.school_id });
    res.json({
      token,
      profile: {
        id: profile.id,
        name: profile.name,
        phone: profile.phone,
        role: profile.role,
        contact_email: profile.contact_email,
        designation: profile.designation,
        school_id: profile.school_id,
      },
      school_name: profile.school.name,
    });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

authRouter.get('/me', requireAuth, async (req, res, next) => {
  try {
    if (isSuperAdmin(req.user!)) {
      const platformAdmin = await db.platformAdmin.findUnique({ where: { id: req.user!.sub } });
      if (!platformAdmin) return next(unauthorized('account not found'));
      return res.json({
        profile: {
          id: platformAdmin.id,
          name: platformAdmin.name,
          phone: platformAdmin.phone,
          role: 'super_admin',
          contact_email: platformAdmin.email,
          designation: null,
          school_id: null,
        },
        school_name: '',
      });
    }

    const profile = await db.profile.findUnique({ where: { id: req.user!.sub }, include: { school: true } });
    if (!profile) return next(unauthorized('profile not found'));
    res.json({
      profile: {
        id: profile.id,
        name: profile.name,
        phone: profile.phone,
        role: profile.role,
        contact_email: profile.contact_email,
        designation: profile.designation,
        school_id: profile.school_id,
      },
      school_name: profile.school.name,
    });
  } catch (err) {
    next(err);
  }
});

// Purely an audit hook — there's no server-side session to invalidate
// (auth is a stateless JWT the client just discards), so this always
// succeeds; it only records admin/super-admin logouts per the platform
// audit-log spec.
authRouter.post('/logout', requireAuth, async (req, res, next) => {
  try {
    if (isSuperAdmin(req.user!)) {
      const platformAdmin = await db.platformAdmin.findUnique({ where: { id: req.user!.sub } });
      if (platformAdmin) {
        await logAudit({
          actorType: 'platform_admin',
          actorId: platformAdmin.id,
          actorLabel: platformAdmin.name,
          action: 'super_admin.logout',
        });
      }
    } else if (req.user!.role === 'admin') {
      const profile = await db.profile.findUnique({ where: { id: req.user!.sub } });
      if (profile) {
        await logAudit({ actorType: 'admin', actorId: profile.id, actorLabel: profile.name, action: 'admin.logout' });
      }
    }
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

const updateMeSchema = z.object({ name: z.string().min(1) });

// Mirrors update_own_profile(): self-service edit restricted to a
// display-only column.
authRouter.patch('/me', requireAuth, async (req, res, next) => {
  try {
    const body = updateMeSchema.parse(req.body);
    if (isSuperAdmin(req.user!)) {
      await db.platformAdmin.update({ where: { id: req.user!.sub }, data: { name: body.name } });
    } else {
      await db.profile.update({ where: { id: req.user!.sub }, data: { name: body.name } });
    }
    res.json({ ok: true });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updatePasswordSchema = z.object({ newPassword: z.string().min(6) });

authRouter.patch('/password', requireAuth, async (req, res, next) => {
  try {
    const body = updatePasswordSchema.parse(req.body);
    const password_hash = await bcrypt.hash(body.newPassword, 10);
    if (isSuperAdmin(req.user!)) {
      await db.platformAdmin.update({ where: { id: req.user!.sub }, data: { password_hash } });
    } else {
      await db.profile.update({ where: { id: req.user!.sub }, data: { password_hash } });
    }
    res.json({ ok: true });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
