import { Prisma } from '@prisma/client';
import { db } from '../db';

type AuditEntry = {
  // 'system' covers the automatic substitute-assignment engine, which has no
  // human actor (see src/services/substituteAssignment.ts) — everything else
  // about this helper's original platform-admin-only usage is unchanged.
  actorType: 'platform_admin' | 'admin' | 'system';
  actorId?: string;
  actorLabel: string;
  action: string;
  targetType?: string;
  targetId?: string;
  targetLabel?: string;
  metadata?: Record<string, Prisma.JsonValue>;
};

/** Resolves the display name to stamp onto an audit-log row for the calling
 * Super Admin (audit rows always want a readable name, not a raw uuid). */
export async function platformAdminLabel(id: string): Promise<string> {
  const admin = await db.platformAdmin.findUnique({ where: { id }, select: { name: true } });
  return admin?.name ?? id;
}

/** Writes one audit-log row. Originally only ever called from the
 * /platform/* routes and login/logout — never from a student/parent-facing
 * route — so it structurally could not carry student or parent data. Also
 * called from the teacher-absence/substitute-assignment flow now (admin and
 * system actors only, still never a student/parent-facing route), so that
 * invariant still holds. */
export async function logAudit(entry: AuditEntry): Promise<void> {
  await db.auditLog.create({
    data: {
      actor_type: entry.actorType,
      actor_id: entry.actorId ?? null,
      actor_label: entry.actorLabel,
      action: entry.action,
      target_type: entry.targetType ?? null,
      target_id: entry.targetId ?? null,
      target_label: entry.targetLabel ?? null,
      metadata: entry.metadata as Prisma.InputJsonValue | undefined,
    },
  });
}
