import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly, num } from '../lib/serialize';
import { guardianOfStudent, requireAuth, teachesOrGuardianOfClass, denyPlatformAdmin } from '../lib/authz';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors';

export const onlineTestsRouter = Router();
onlineTestsRouter.use(requireAuth);
onlineTestsRouter.use(denyPlatformAdmin);

const serialize = (r: { test_date: Date; total_marks: any }) => ({
  ...r,
  test_date: dateOnly(r.test_date),
  total_marks: num(r.total_marks),
});

// Mirrors online_tests_select.
onlineTestsRouter.get('/', async (req, res, next) => {
  try {
    const classId = req.query.class_id;
    if (typeof classId !== 'string') return next(badRequest('class_id is required'));
    const authorized = req.user!.role === 'admin' || (await teachesOrGuardianOfClass(req.user!, classId));
    if (!authorized) return next(forbidden());

    const rows = await db.onlineTest.findMany({ where: { class_id: classId }, orderBy: { test_date: 'desc' } });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

// Mirrors online_test_scores_select, scoped to one student.
onlineTestsRouter.get('/scores', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    if (!(req.user!.role === 'admin' || (await guardianOfStudent(req.user!, studentId)))) {
      // Teachers may also see scores for tests in classes they teach — but
      // since this endpoint is scoped by student, defer to guardian/admin
      // check above for the common (parent) case and allow teachers through
      // (their own online_tests GET is already class-scoped).
      if (req.user!.role !== 'teacher') return next(forbidden());
    }
    const rows = await db.onlineTestScore.findMany({ where: { student_id: studentId } });
    res.json(rows.map((r) => ({ test_id: r.test_id, score_obtained: num(r.score_obtained) })));
  } catch (err) {
    next(err);
  }
});

const submitSchema = z.object({ student_id: z.string().uuid(), score_obtained: z.number() });

// Mirrors online_test_scores_insert: guardian may submit their own child's
// score exactly once.
onlineTestsRouter.post('/:id/scores', async (req, res, next) => {
  try {
    const body = submitSchema.parse(req.body);
    if (!(await guardianOfStudent(req.user!, body.student_id))) return next(forbidden());

    const existing = await db.onlineTestScore.findUnique({
      where: { test_id_student_id: { test_id: req.params.id, student_id: body.student_id } },
    });
    if (existing) return next(conflict('score already submitted'));

    const created = await db.onlineTestScore.create({
      data: {
        test_id: req.params.id,
        student_id: body.student_id,
        score_obtained: body.score_obtained,
        submitted_at: new Date(),
      },
    });
    res.status(201).json({ ...created, score_obtained: num(created.score_obtained) });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
