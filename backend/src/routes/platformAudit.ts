import { Router } from 'express';
import { db } from '../db';
import { requireAuth, requireSuperAdmin } from '../lib/authz';

// Read-only platform audit trail. Every row is written by platformSchools/
// platformAdmins/auth — school + admin lifecycle events and admin/super-admin
// login/logout only, so this can never surface student or parent data.
export const platformAuditRouter = Router();
platformAuditRouter.use(requireAuth);
platformAuditRouter.use(requireSuperAdmin);

platformAuditRouter.get('/', async (req, res, next) => {
  try {
    const limit = Math.min(Number(req.query.limit) || 50, 200);
    const cursor = typeof req.query.before === 'string' ? req.query.before : undefined;

    const rows = await db.auditLog.findMany({
      take: limit,
      orderBy: { created_at: 'desc' },
      ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    });
    res.json(rows);
  } catch (err) {
    next(err);
  }
});
