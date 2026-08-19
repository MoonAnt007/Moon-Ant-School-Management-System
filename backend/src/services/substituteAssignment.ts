import { Prisma, AttendanceAssignment, TeacherAbsence } from '@prisma/client';
import { db } from '../db';
import { dateOnly, timeOnly } from '../lib/serialize';
import { logAudit } from '../lib/audit';

type Tx = Prisma.TransactionClient;

const MS_PER_DAY = 24 * 60 * 60 * 1000;

function* eachDay(from: Date, to: Date): Generator<Date> {
  for (let t = from.getTime(); t <= to.getTime(); t += MS_PER_DAY) {
    yield new Date(t);
  }
}

function overlaps(aStart: Date, aEnd: Date, bStart: Date, bEnd: Date): boolean {
  return aStart < bEnd && bStart < aEnd;
}

export type AssignmentOutcome = {
  assignment: AttendanceAssignment;
  classId: string;
  regularTeacherId: string;
  substituteTeacherId: string | null;
  found: boolean;
};

/** Finds and assigns the best eligible substitute for one (class, date),
 * upserting the single AttendanceAssignment row for that natural key. Must
 * be called inside a Serializable transaction (see withSerializableRetry in
 * ../lib/withRetry.ts) so two concurrent absence-approvals can't both pick
 * the same "free" teacher.
 *
 * Idempotent by default (spec section 31): if a row already exists for this
 * (class, date), it's returned as-is with no reselection — pass
 * `force: true` only when the situation genuinely changed (the current
 * substitute themself became unavailable — see repairAssignmentsBrokenBy). */
export async function findSubstituteForClassDate(
  tx: Tx,
  params: { schoolId: string; classId: string; date: Date; regularTeacherId: string; teacherAbsenceId: string },
  opts: { force?: boolean } = {}
): Promise<AssignmentOutcome> {
  const { schoolId, classId, date, regularTeacherId, teacherAbsenceId } = params;

  if (!opts.force) {
    const existing = await tx.attendanceAssignment.findUnique({
      where: { class_id_assignment_date: { class_id: classId, assignment_date: date } },
    });
    if (existing) {
      return {
        assignment: existing,
        classId,
        regularTeacherId,
        substituteTeacherId: existing.substitute_teacher_id,
        found: existing.status === 'active',
      };
    }
  }

  // This app's timetable has no working day_of_week concept in practice (the
  // create/update APIs never accept it, so every existing slot has it null)
  // — every slot is effectively "every day". The first slot by sort_order is
  // therefore the best available heuristic for "when this class's daily
  // attendance is normally taken", used only as an informational anchor for
  // the busy-check and for display — never for attendance authorization
  // itself, which stays class+day grain (see AttendanceAssignment's schema
  // comment).
  const anchorSlot = await tx.timetableSlot.findFirst({
    where: { class_id: classId },
    orderBy: { sort_order: 'asc' },
  });

  const candidates = await tx.profile.findMany({
    where: { school_id: schoolId, role: 'teacher', is_active: true, id: { not: regularTeacherId } },
    select: { id: true },
  });
  let candidateIds = candidates.map((c) => c.id);

  // Exclusion 1: busy teaching another class at the anchor's time.
  if (candidateIds.length && anchorSlot) {
    const busySlots = await tx.timetableSlot.findMany({
      where: { teacher_id: { in: candidateIds }, class_id: { not: classId } },
      select: { teacher_id: true, start_time: true, end_time: true },
    });
    const busyIds = new Set(
      busySlots
        .filter((s) => overlaps(s.start_time, s.end_time, anchorSlot.start_time, anchorSlot.end_time))
        .map((s) => s.teacher_id as string)
    );
    candidateIds = candidateIds.filter((id) => !busyIds.has(id));
  }

  // Exclusion 2: absent or on approved leave that date.
  if (candidateIds.length) {
    const absences = await tx.teacherAbsence.findMany({
      where: {
        teacher_id: { in: candidateIds },
        status: 'approved',
        from_date: { lte: date },
        to_date: { gte: date },
      },
      select: { teacher_id: true },
    });
    const absentIds = new Set(absences.map((a) => a.teacher_id));
    candidateIds = candidateIds.filter((id) => !absentIds.has(id));
  }

  // Exclusion 3: already an active substitute elsewhere with an overlapping
  // (or unknown, i.e. period-less) slot that day — and tally same-day
  // substitute counts for the fairness tie-break below.
  const assignmentCountToday = new Map<string, number>();
  if (candidateIds.length) {
    const conflicting = await tx.attendanceAssignment.findMany({
      where: { assignment_date: date, status: 'active', substitute_teacher_id: { in: candidateIds } },
      select: { substitute_teacher_id: true, timetable_slot: { select: { start_time: true, end_time: true } } },
    });
    const conflictIds = new Set<string>();
    for (const c of conflicting) {
      const id = c.substitute_teacher_id as string;
      assignmentCountToday.set(id, (assignmentCountToday.get(id) ?? 0) + 1);
      // Can't prove non-overlap without period info on either side, so treat
      // as a conflict rather than risk a double-booking — the accepted gap
      // documented on the AttendanceAssignment model / migration index.
      if (!anchorSlot || !c.timetable_slot) {
        conflictIds.add(id);
      } else if (overlaps(c.timetable_slot.start_time, c.timetable_slot.end_time, anchorSlot.start_time, anchorSlot.end_time)) {
        conflictIds.add(id);
      }
    }
    candidateIds = candidateIds.filter((id) => !conflictIds.has(id));
  }

  // Priority: same subject as the anchor slot (where data supports it) >
  // fewer substitute assignments already today > deterministic id order.
  let sameSubjectIds = new Set<string>();
  if (candidateIds.length && anchorSlot?.subject_id) {
    const matches = await tx.teacherClassSubject.findMany({
      where: { class_id: classId, subject_id: anchorSlot.subject_id, teacher_id: { in: candidateIds } },
      select: { teacher_id: true },
    });
    sameSubjectIds = new Set(matches.map((m) => m.teacher_id));
  }

  candidateIds.sort((a, b) => {
    const aSubj = sameSubjectIds.has(a) ? 0 : 1;
    const bSubj = sameSubjectIds.has(b) ? 0 : 1;
    if (aSubj !== bSubj) return aSubj - bSubj;
    const aCount = assignmentCountToday.get(a) ?? 0;
    const bCount = assignmentCountToday.get(b) ?? 0;
    if (aCount !== bCount) return aCount - bCount;
    return a < b ? -1 : a > b ? 1 : 0;
  });

  const winnerId = candidateIds[0] ?? null;

  const data = {
    school_id: schoolId,
    class_id: classId,
    assignment_date: date,
    regular_teacher_id: regularTeacherId,
    substitute_teacher_id: winnerId,
    teacher_absence_id: teacherAbsenceId,
    timetable_slot_id: anchorSlot?.id ?? null,
    assignment_method: 'auto' as const,
    status: (winnerId ? 'active' : 'no_substitute_found') as 'active' | 'no_substitute_found',
  };

  const assignment = await tx.attendanceAssignment.upsert({
    where: { class_id_assignment_date: { class_id: classId, assignment_date: date } },
    create: data,
    update: data,
  });

  return { assignment, classId, regularTeacherId, substituteTeacherId: winnerId, found: Boolean(winnerId) };
}

/** Fans out an approved TeacherAbsence into one findSubstituteForClassDate
 * call per (day in range) x (class this teacher is incharge of). Caller must
 * cap the absence's date range before invoking this (see teacherAbsences.ts)
 * — this function itself does not bound the loop. */
export async function runSubstituteSearchForAbsence(tx: Tx, absence: TeacherAbsence): Promise<AssignmentOutcome[]> {
  const classes = await tx.class.findMany({
    where: { school_id: absence.school_id, incharge_teacher_id: absence.teacher_id, is_active: true },
    select: { id: true },
  });

  const outcomes: AssignmentOutcome[] = [];
  for (const date of eachDay(absence.from_date, absence.to_date)) {
    for (const klass of classes) {
      outcomes.push(
        await findSubstituteForClassDate(tx, {
          schoolId: absence.school_id,
          classId: klass.id,
          date,
          regularTeacherId: absence.teacher_id,
          teacherAbsenceId: absence.id,
        })
      );
    }
  }
  return outcomes;
}

/** "Substitute becomes unavailable" (spec section 17): when [teacherId]'s
 * own absence gets approved for a range that overlaps a class/date where
 * they are currently the ACTIVE substitute, re-run selection for that row
 * (excluding them, since they're now in the absence table too) instead of
 * leaving a stale assignment authorizing someone who is now absent. This is
 * the only trigger for this codebase can detect synchronously — there's no
 * background job runner here for other unavailability causes (flagged in
 * the implementation plan, not silently dropped). */
export async function repairAssignmentsBrokenBy(tx: Tx, teacherId: string, from: Date, to: Date): Promise<AssignmentOutcome[]> {
  const broken = await tx.attendanceAssignment.findMany({
    where: { substitute_teacher_id: teacherId, status: 'active', assignment_date: { gte: from, lte: to } },
  });

  const outcomes: AssignmentOutcome[] = [];
  for (const row of broken) {
    outcomes.push(
      await findSubstituteForClassDate(
        tx,
        {
          schoolId: row.school_id,
          classId: row.class_id,
          date: row.assignment_date,
          regularTeacherId: row.regular_teacher_id,
          teacherAbsenceId: row.teacher_absence_id,
        },
        { force: true }
      )
    );
  }
  return outcomes;
}

/** Notification + audit for one outcome, called AFTER the transaction that
 * produced it has committed (matching this codebase's existing convention —
 * see platformSettings.ts — and spec section 35: a notification failure
 * must not roll back an already-successful assignment). Errors are caught
 * and logged rather than thrown. */
export async function notifyAssignmentOutcome(outcome: AssignmentOutcome): Promise<void> {
  try {
    const [klass, substitute] = await Promise.all([
      db.class.findUnique({ where: { id: outcome.classId }, select: { name: true, section: true, school_id: true } }),
      outcome.substituteTeacherId
        ? db.profile.findUnique({ where: { id: outcome.substituteTeacherId }, select: { name: true } })
        : Promise.resolve(null),
    ]);
    if (!klass) return;
    const classLabel = `${klass.name} - ${klass.section}`;
    const dateLabel = dateOnly(outcome.assignment.assignment_date);
    const slot = outcome.assignment.timetable_slot_id
      ? await db.timetableSlot.findUnique({ where: { id: outcome.assignment.timetable_slot_id }, select: { label: true, start_time: true, end_time: true } })
      : null;
    const periodLabel = slot ? slot.label || `${timeOnly(slot.start_time)}-${timeOnly(slot.end_time)}` : null;
    const periodSuffix = periodLabel ? `, ${periodLabel}` : '';

    if (outcome.found && outcome.substituteTeacherId) {
      await db.notification.create({
        data: {
          school_id: klass.school_id,
          title: 'Substitute attendance assignment',
          message: `You have been assigned to take attendance for Class ${classLabel}${periodSuffix} on ${dateLabel}.`,
          audience_type: 'user',
          audience_user_id: outcome.substituteTeacherId,
        },
      });
      await logAudit({
        actorType: 'system',
        actorLabel: 'Automatic substitute assignment',
        action: 'substitute.assigned',
        targetType: 'attendance_assignment',
        targetId: outcome.assignment.id,
        targetLabel: classLabel,
        metadata: {
          class_id: outcome.classId,
          regular_teacher_id: outcome.regularTeacherId,
          substitute_teacher_id: outcome.substituteTeacherId,
          assignment_date: dateLabel,
          method: 'auto',
        },
      });
    } else {
      await db.notification.create({
        data: {
          school_id: klass.school_id,
          title: 'No substitute available',
          message: `No available substitute teacher found for Class ${classLabel}${periodSuffix} on ${dateLabel}.`,
          audience_type: 'role',
          audience_role: 'admin',
        },
      });
      await logAudit({
        actorType: 'system',
        actorLabel: 'Automatic substitute assignment',
        action: 'substitute.none_found',
        targetType: 'attendance_assignment',
        targetId: outcome.assignment.id,
        targetLabel: classLabel,
        metadata: { class_id: outcome.classId, regular_teacher_id: outcome.regularTeacherId, assignment_date: dateLabel },
      });
    }
  } catch (err) {
    // Per spec section 35: don't fail/rollback a successful assignment over
    // a notification hiccup — just log it for later investigation/retry.
    console.error('notifyAssignmentOutcome failed', err);
  }
}
