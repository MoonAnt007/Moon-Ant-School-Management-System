import { Prisma } from '@prisma/client';
import { db } from '../db';

type AuditEntry = {
  actorType: 'platform_admin' | 'admin';
  actorId: string;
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

/** Writes one platform audit-log row. Only ever called from the /platform/*
 * routes and login/logout — never from a student/parent-facing route — so
 * it structurally cannot end up carrying student or parent data. */
export async function logAudit(entry: AuditEntry): Promise<void> {
  await db.auditLog.create({
    data: {
      actor_type: entry.actorType,
      actor_id: entry.actorId,
      actor_label: entry.actorLabel,
      action: entry.action,
      target_type: entry.targetType ?? null,
      target_id: entry.targetId ?? null,
      target_label: entry.targetLabel ?? null,
      metadata: entry.metadata as Prisma.InputJsonValue | undefined,
    },
  });
}
