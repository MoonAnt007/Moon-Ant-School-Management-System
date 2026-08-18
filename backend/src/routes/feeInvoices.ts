import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { dateOnly, num } from '../lib/serialize';
import { guardianOfStudent, isAdmin, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const feeInvoicesRouter = Router();
feeInvoicesRouter.use(requireAuth);
feeInvoicesRouter.use(denyPlatformAdmin);

const serialize = (r: { total_amount: any; due_date: Date }) => ({
  ...r,
  total_amount: num(r.total_amount),
  due_date: dateOnly(r.due_date),
});

async function canSeeStudentFees(user: any, studentId: string): Promise<boolean> {
  return isAdmin(user) || guardianOfStudent(user, studentId);
}

// Mirrors fee_invoices_select.
feeInvoicesRouter.get('/', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    if (!(await canSeeStudentFees(req.user!, studentId))) return next(forbidden());

    const rows = await db.feeInvoice.findMany({ where: { student_id: studentId }, orderBy: { due_date: 'asc' } });
    res.json(rows.map(serialize));
  } catch (err) {
    next(err);
  }
});

// fee_invoice_balances is a derived, append-only-ledger view — same access
// rule as the underlying fee_invoices/fee_payments tables.
feeInvoicesRouter.get('/balances', async (req, res, next) => {
  try {
    const studentId = req.query.student_id;
    if (typeof studentId !== 'string') return next(badRequest('student_id is required'));
    if (!(await canSeeStudentFees(req.user!, studentId))) return next(forbidden());

    const rows: any[] = await db.$queryRaw`
      SELECT invoice_id, student_id, total_amount, paid_amount, pending_amount, is_fully_paid
      FROM fee_invoice_balances WHERE student_id = ${studentId}::uuid`;
    res.json(
      rows.map((r) => ({
        invoice_id: r.invoice_id,
        student_id: r.student_id,
        total_amount: num(r.total_amount),
        paid_amount: num(r.paid_amount),
        pending_amount: num(r.pending_amount),
        is_fully_paid: r.is_fully_paid,
      })),
    );
  } catch (err) {
    next(err);
  }
});

const paySchema = z.object({
  amount: z.number().positive(),
  method: z.string().nullable().optional(),
  transaction_ref: z.string().nullable().optional(),
});

// Mirrors pay_fee() RPC exactly: a parent can never write an arbitrary
// "already paid" value directly, only append a validated payment row.
feeInvoicesRouter.post('/:invoiceId/pay', async (req, res, next) => {
  try {
    const invoice = await db.feeInvoice.findUnique({ where: { id: req.params.invoiceId } });
    if (!invoice) return next(notFound('invoice not found'));
    if (!(await canSeeStudentFees(req.user!, invoice.student_id))) return next(forbidden());

    const body = paySchema.parse(req.body);
    const payment = await db.feePayment.create({
      data: {
        invoice_id: req.params.invoiceId,
        amount: body.amount,
        method: body.method || null,
        transaction_ref: body.transaction_ref || null,
        recorded_by: req.user!.sub,
      },
    });
    res.status(201).json({ ...payment, amount: num(payment.amount) });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
