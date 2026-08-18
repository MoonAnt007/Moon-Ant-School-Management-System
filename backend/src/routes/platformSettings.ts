import { Router } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { db } from '../db';
import { requireAuth, requireSuperAdmin } from '../lib/authz';
import { logAudit, platformAdminLabel } from '../lib/audit';
import { badRequest } from '../lib/errors';

// Minimal key-value platform settings surface (spec's "Platform Settings"
// sidebar item). Deliberately generic rather than a fixed schema, since the
// spec doesn't define concrete settings fields yet.
export const platformSettingsRouter = Router();
platformSettingsRouter.use(requireAuth);
platformSettingsRouter.use(requireSuperAdmin);

platformSettingsRouter.get('/', async (_req, res, next) => {
  try {
    const rows = await db.platformSetting.findMany();
    const settings: Record<string, unknown> = {};
    for (const row of rows) settings[row.key] = row.value;
    res.json(settings);
  } catch (err) {
    next(err);
  }
});

const patchSchema = z.record(z.string(), z.any());

platformSettingsRouter.patch('/', async (req, res, next) => {
  try {
    const body = patchSchema.parse(req.body);
    await db.$transaction(
      Object.entries(body).map(([key, value]) =>
        db.platformSetting.upsert({
          where: { key },
          create: { key, value: value as Prisma.InputJsonValue },
          update: { value: value as Prisma.InputJsonValue, updated_at: new Date() },
        }),
      ),
    );

    await logAudit({
      actorType: 'platform_admin',
      actorId: req.user!.sub,
      actorLabel: await platformAdminLabel(req.user!.sub),
      action: 'platform_settings.updated',
      metadata: { keys: Object.keys(body) },
    });

    const rows = await db.platformSetting.findMany();
    const settings: Record<string, unknown> = {};
    for (const row of rows) settings[row.key] = row.value;
    res.json(settings);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
