import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { db } from '../db';
import { isAdmin, isAdminWithPermission, isInchargeOfStudent, normalizePhone, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, conflict, forbidden } from '../lib/errors';

export const adminRouter = Router();
adminRouter.use(requireAuth);
adminRouter.use(denyPlatformAdmin);

const provisionSchema = z.object({
  role: z.enum(['teacher', 'parent', 'admin']),
  name: z.string().min(1),
  phone: z.string().min(1),
  password: z.string().min(1),
  designation: z.string().nullable().optional(),
  contact_email: z.string().nullable().optional(),
  subject_id: z.string().uuid().nullable().optional(),
  class_subject_assignments: z.array(z.object({ class_id: z.string().uuid(), subject_id: z.string().uuid() })).optional(),
  guardian_links: z
    .array(z.object({ student_id: z.string().uuid(), relationship: z.string(), is_primary: z.boolean().optional() }))
    .optional(),
});

// Replaces the admin-provision-account Edge Function: `profiles` has no
// client-writable insert path at all — this is the only way a new login
// account gets created. Unlike the original (which had to create-then-
// roll-back a separate Supabase Auth user on failure), everything here is
// one Postgres transaction, so a mid-way failure just aborts cleanly.
//
// Two callers are allowed: an admin (any role), or a class-incharge teacher
// provisioning a parent login for one of their own incharge students only.
adminRouter.post('/provision-account', async (req, res, next) => {
  try {
    const body = provisionSchema.parse(req.body);

    if (body.role === 'parent' && (!body.guardian_links || body.guardian_links.length === 0)) {
      return next(badRequest('parent accounts require at least one guardian_links entry'));
    }

    if (isAdmin(req.user!)) {
      const permissionKey = body.role === 'teacher' ? 'staff.create' : body.role === 'parent' ? 'parents.create' : null;
      if (permissionKey && !(await isAdminWithPermission(req.user!, permissionKey))) return next(forbidden());
    } else {
      if (body.role !== 'parent') return next(forbidden('only an admin can create this account type'));
      const allIncharge = await Promise.all(
        body.guardian_links!.map((g) => isInchargeOfStudent(req.user!, g.student_id)),
      );
      if (allIncharge.some((ok) => !ok)) {
        return next(forbidden('can only create parent logins for students in your incharge class'));
      }
    }

    const phone = normalizePhone(body.phone);
    if (phone.length !== 10) return next(badRequest('phone must contain 10 digits'));

    const existing = await db.profile.findFirst({ where: { school_id: req.user!.schoolId!, phone } });
    if (existing) return next(conflict('phone already registered in this school'));

    const password_hash = await bcrypt.hash(body.password, 10);

    const created = await db.$transaction(async (tx) => {
      const profile = await tx.profile.create({
        data: {
          school_id: req.user!.schoolId!,
          role: body.role,
          name: body.name.trim(),
          phone,
          password_hash,
          contact_email: body.contact_email?.trim() || null,
          designation: body.designation?.trim() || null,
          subject_id: body.subject_id || null,
        },
      });

      if (body.role === 'teacher' && body.class_subject_assignments?.length) {
        await tx.teacherClassSubject.createMany({
          data: body.class_subject_assignments.map((a) => ({
            teacher_id: profile.id,
            class_id: a.class_id,
            subject_id: a.subject_id,
          })),
        });
      }

      if (body.role === 'parent' && body.guardian_links?.length) {
        await tx.studentGuardian.createMany({
          data: body.guardian_links.map((g) => ({
            student_id: g.student_id,
            guardian_id: profile.id,
            relationship: g.relationship,
            is_primary: g.is_primary ?? false,
          })),
        });
      }

      return profile;
    });

    res.status(201).json({ profile_id: created.id });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
