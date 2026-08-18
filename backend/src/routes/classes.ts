import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isAdminWithPermission, requireAuth, scopedClassIds, denyPlatformAdmin } from '../lib/authz';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors';

export const classesRouter = Router();
classesRouter.use(requireAuth);
classesRouter.use(denyPlatformAdmin);

// Mirrors classes_select.
classesRouter.get('/', async (req, res, next) => {
  try {
    const classIds = await scopedClassIds(req.user!);
    const rows = await db.class.findMany({
      where: {
        school_id: req.user!.schoolId!,
        is_active: true,
        ...(classIds === 'all' ? {} : { id: { in: classIds } }),
      },
      orderBy: { name: 'asc' },
    });
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

const resolveSchema = z.object({
  name: z.string().min(1),
  section: z.string(),
  academic_year: z.string().min(1),
});

// Finds an existing class matching name/section/year, or creates one
// (admin-only create, matching classes_write) — mirrors
// RosterRepository.resolveOrCreateClass.
classesRouter.post('/resolve', async (req, res, next) => {
  try {
    const body = resolveSchema.parse(req.body);
    const existing = await db.class.findFirst({
      where: {
        school_id: req.user!.schoolId!,
        name: body.name,
        section: body.section,
        academic_year: body.academic_year,
      },
    });
    if (existing) return res.json(existing);

    if (!(await isAdminWithPermission(req.user!, 'academics.classes'))) return next(forbidden());
    const created = await db.class.create({
      data: { school_id: req.user!.schoolId!, name: body.name, section: body.section, academic_year: body.academic_year },
    });
    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

// Mirrors classes_write (admin-only) — lets an admin add a classroom
// directly (rather than only implicitly via resolveOrCreateClass).
classesRouter.post('/', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'academics.classes'))) return next(forbidden());
    const body = resolveSchema.parse(req.body);
    const existing = await db.class.findFirst({
      where: {
        school_id: req.user!.schoolId!,
        name: body.name,
        section: body.section,
        academic_year: body.academic_year,
      },
    });
    if (existing) return next(conflict('A classroom with this name, section and academic year already exists.'));

    const created = await db.class.create({
      data: { school_id: req.user!.schoolId!, name: body.name, section: body.section, academic_year: body.academic_year },
    });
    res.status(201).json(created);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const updateSchema = z.object({
  name: z.string().min(1).optional(),
  section: z.string().optional(),
  academic_year: z.string().min(1).optional(),
  incharge_teacher_id: z.string().uuid().nullable().optional(),
  is_active: z.boolean().optional(),
});

// Mirrors classes_write (admin-only) — used by setClassIncharge as well as
// editing/deactivating a classroom's own name/section/academic_year.
classesRouter.patch('/:id', async (req, res, next) => {
  try {
    if (!(await isAdminWithPermission(req.user!, 'academics.classes'))) return next(forbidden());
    const body = updateSchema.parse(req.body);
    const klass = await db.class.findUnique({ where: { id: req.params.id } });
    if (!klass || klass.school_id !== req.user!.schoolId!) return next(notFound());

    if (body.name !== undefined || body.section !== undefined || body.academic_year !== undefined) {
      const conflicting = await db.class.findFirst({
        where: {
          school_id: req.user!.schoolId!,
          id: { not: req.params.id },
          name: body.name ?? klass.name,
          section: body.section ?? klass.section,
          academic_year: body.academic_year ?? klass.academic_year,
        },
      });
      if (conflicting) return next(conflict('A classroom with this name, section and academic year already exists.'));
    }

    const updated = await db.class.update({
      where: { id: req.params.id },
      data: body,
    });
    res.json(updated);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
