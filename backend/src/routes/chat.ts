import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { isChatParticipant, requireAuth, denyPlatformAdmin } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';

export const chatRouter = Router();
chatRouter.use(requireAuth);
chatRouter.use(denyPlatformAdmin);

// Mirrors ChatRepository.fetchThreads: every thread I participate in, with
// the other participant's name/role and the full message history.
chatRouter.get('/threads', async (req, res, next) => {
  try {
    const myId = req.user!.sub;
    const myLinks = await db.chatParticipant.findMany({ where: { profile_id: myId } });
    const threads = [];
    for (const link of myLinks) {
      const participants = await db.chatParticipant.findMany({ where: { thread_id: link.thread_id } });
      const otherId = participants.find((p) => p.profile_id !== myId)?.profile_id ?? myId;
      const other = await db.profile.findUnique({ where: { id: otherId } });
      const messages = await db.chatMessage.findMany({
        where: { thread_id: link.thread_id },
        orderBy: { created_at: 'asc' },
      });
      threads.push({
        id: link.thread_id,
        other_profile: other ? { id: other.id, name: other.name, role: other.role } : null,
        messages: messages.map((m) => ({ id: m.id, thread_id: m.thread_id, sender_id: m.sender_id, body: m.body, created_at: m.created_at })),
      });
    }
    res.json(threads);
  } catch (err) {
    next(err);
  }
});

const startSchema = z.object({ other_profile_id: z.string().uuid() });

// Mirrors start_chat_thread() RPC: creates (or reuses) a 1:1 thread, enforces
// valid pairings (parent<->staff, not parent<->parent, not self-chat).
chatRouter.post('/threads/start', async (req, res, next) => {
  try {
    const user = req.user!;
    const body = startSchema.parse(req.body);
    if (body.other_profile_id === user.sub) return next(badRequest('cannot start a thread with yourself'));

    const other = await db.profile.findFirst({ where: { id: body.other_profile_id, school_id: user.schoolId! } });
    if (!other) return next(notFound('recipient not found in your school'));
    if (user.role === 'parent' && other.role === 'parent') return next(forbidden('parents cannot message each other'));

    const myLinks = await db.chatParticipant.findMany({ where: { profile_id: user.sub } });
    for (const link of myLinks) {
      const hasOther = await db.chatParticipant.findFirst({
        where: { thread_id: link.thread_id, profile_id: other.id },
      });
      if (hasOther) return res.json({ id: link.thread_id });
    }

    const thread = await db.chatThread.create({ data: { school_id: user.schoolId! } });
    await db.chatParticipant.createMany({
      data: [
        { thread_id: thread.id, profile_id: user.sub },
        { thread_id: thread.id, profile_id: other.id },
      ],
    });
    res.status(201).json({ id: thread.id });
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});

const messageSchema = z.object({ body: z.string().min(1) });

// Mirrors chat_messages_insert: sender_id = self AND is_chat_participant().
chatRouter.post('/threads/:id/messages', async (req, res, next) => {
  try {
    if (!(await isChatParticipant(req.user!, req.params.id))) return next(forbidden());
    const body = messageSchema.parse(req.body);
    const message = await db.chatMessage.create({
      data: { thread_id: req.params.id, sender_id: req.user!.sub, body: body.body },
    });
    res.status(201).json(message);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
