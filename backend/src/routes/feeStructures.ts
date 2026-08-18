import { Router } from 'express';
import { db } from '../db';
import { dateOnly, num } from '../lib/serialize';
import { requireAuth, denyPlatformAdmin } from '../lib/authz';
import { notFound } from '../lib/errors';

export const feeStructuresRouter = Router();
feeStructuresRouter.use(requireAuth);
feeStructuresRouter.use(denyPlatformAdmin);

const serialize = (r: { total_amount: any; due_date: Date }) => ({
  ...r,
  total_amount: num(r.total_amount),
  due_date: dateOnly(r.due_date),
});

// Mirrors fee_structures_select (readable by anyone in-school).
feeStructuresRouter.get('/:id', async (req, res, next) => {
  try {
    const row = await db.feeStructure.findUnique({ where: { id: req.params.id } });
    if (!row || row.school_id !== req.user!.schoolId!) return next(notFound());
    res.json(serialize(row));
  } catch (err) {
    next(err);
  }
});
