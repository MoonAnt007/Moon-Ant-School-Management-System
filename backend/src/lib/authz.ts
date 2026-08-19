// Direct ports of the RLS helper functions from supabase/schema.sql section
// 16 (my_role, my_school_id, is_admin, teaches_class, guardian_of_student,
// is_chat_participant). There is no auth.uid()/RLS in this backend — every
// route calls these explicitly with the authenticated user attached by
// requireAuth, in the same combinations the original policies used.
import { Request, Response, NextFunction } from 'express';
import { db } from '../db';
import { verifyToken, JwtPayload } from './jwt';
import { forbidden, unauthorized } from './errors';

export type AuthUser = JwtPayload;

declare global {
  namespace Express {
    interface Request {
      user?: AuthUser;
    }
  }
}

export function requireAuth(req: Request, _res: Response, next: NextFunction) {
  const header = req.headers.authorization;
  if (!header?.startsWith('Bearer ')) return next(unauthorized('missing bearer token'));
  try {
    req.user = verifyToken(header.slice('Bearer '.length));
    next();
  } catch {
    next(unauthorized('invalid or expired token'));
  }
}

/** Matches normalize_phone(): last 10 digits of any phone input. */
export function normalizePhone(phone: string): string {
  return (phone ?? '').replace(/\D/g, '').slice(-10);
}

export function isAdmin(user: AuthUser): boolean {
  return user.role === 'admin';
}

export function isSuperAdmin(user: AuthUser): boolean {
  return user.role === 'super_admin';
}

/** Guards every /platform/* route: only a Super Admin token may proceed. */
export function requireSuperAdmin(req: Request, _res: Response, next: NextFunction) {
  if (!isSuperAdmin(req.user!)) return next(forbidden());
  next();
}

/** Mandatory hard restriction (not just UI hiding): a Super Admin token has
 * no schoolId, and Prisma silently omits a where-clause key whose value is
 * undefined — so without this explicit deny, `where: { school_id:
 * req.user!.schoolId }` would filter on nothing and leak every school's
 * rows. Add `.use(denyPlatformAdmin)` right after `.use(requireAuth)` on
 * every school-operational router. */
export function denyPlatformAdmin(req: Request, _res: Response, next: NextFunction) {
  if (isSuperAdmin(req.user!)) return next(forbidden('super admin cannot access school operational data'));
  next();
}

/** The fixed set of togglable admin permission keys (spec section 7). A
 * null permissions column (the default for every existing admin) means
 * "everything granted" — see hasPermission(). */
export const PERMISSION_KEYS = [
  'school.view',
  'school.edit',
  'school.settings',
  'staff.view',
  'staff.create',
  'staff.edit',
  'staff.delete',
  'staff.managePermissions',
  'students.view',
  'students.create',
  'students.edit',
  'students.delete',
  'parents.view',
  'parents.create',
  'parents.edit',
  'parents.delete',
  'academics.classes',
  'academics.subjects',
  'academics.timetable',
  'academics.exams',
  'academics.assignments',
  'academics.marks',
  'attendance.manage',
  'attendance.view',
  'attendance.reports',
  'attendance.substitutes',
  'fees.manage',
  'fees.view',
  'fees.reports',
  'reports.generate',
  'reports.export',
] as const;

export type PermissionKey = (typeof PERMISSION_KEYS)[number];

/** profile.permissions === null means every permission is granted — the
 * default for every admin created before (or without) explicit Super Admin
 * configuration, so existing admins keep their current full access. */
export function hasPermission(permissions: unknown, key: PermissionKey): boolean {
  if (permissions == null) return true;
  if (typeof permissions !== 'object') return true;
  const value = (permissions as Record<string, unknown>)[key];
  return value !== false;
}

/** Loads the caller's own admin permissions for a route guard. Only
 * meaningful for role='admin' — returns null (== "all granted") for any
 * other role so callers can pass the result straight to hasPermission(). */
export async function loadAdminPermissions(user: AuthUser): Promise<unknown> {
  if (user.role !== 'admin') return null;
  const profile = await db.profile.findUnique({ where: { id: user.sub }, select: { permissions: true } });
  return profile?.permissions ?? null;
}

/** Drop-in replacement for a bare `isAdmin(user)` guard at a Super-Admin-
 * configurable action (spec section 7): still requires role='admin', but
 * additionally requires the matching permission flag (default: granted,
 * see hasPermission()) — so an existing admin's access is unchanged until a
 * Super Admin explicitly restricts them. */
export async function isAdminWithPermission(user: AuthUser, key: PermissionKey): Promise<boolean> {
  if (!isAdmin(user)) return false;
  const permissions = await loadAdminPermissions(user);
  return hasPermission(permissions, key);
}

export async function teachesClass(user: AuthUser, classId: string): Promise<boolean> {
  const [assignment, inchargeClass] = await Promise.all([
    db.teacherClassSubject.findFirst({ where: { teacher_id: user.sub, class_id: classId } }),
    db.class.findFirst({ where: { id: classId, incharge_teacher_id: user.sub } }),
  ]);
  return Boolean(assignment || inchargeClass);
}

/** True only if [classId]'s incharge_teacher_id is [user] — stricter than
 * teachesClass() (which also allows a teacher merely assigned to teach a
 * subject in that class). Used to gate the class-incharge-only attendance
 * PDF report: a subject teacher who isn't the incharge must not be able to
 * download it just by knowing the class_id. */
export async function isInchargeOfClass(user: AuthUser, classId: string): Promise<boolean> {
  const inchargeClass = await db.class.findFirst({ where: { id: classId, incharge_teacher_id: user.sub } });
  return Boolean(inchargeClass);
}

/** True only if this student's class has [user] as its incharge teacher —
 * stricter than teachesClass(), used to gate who may provision a parent
 * login for a given student. */
export async function isInchargeOfStudent(user: AuthUser, studentId: string): Promise<boolean> {
  const student = await db.student.findUnique({ where: { id: studentId }, select: { class_id: true } });
  if (!student) return false;
  const inchargeClass = await db.class.findFirst({ where: { id: student.class_id, incharge_teacher_id: user.sub } });
  return Boolean(inchargeClass);
}

export async function guardianOfStudent(user: AuthUser, studentId: string): Promise<boolean> {
  const link = await db.studentGuardian.findFirst({
    where: { student_id: studentId, guardian_id: user.sub },
  });
  return Boolean(link);
}

export async function isChatParticipant(user: AuthUser, threadId: string): Promise<boolean> {
  const link = await db.chatParticipant.findFirst({
    where: { thread_id: threadId, profile_id: user.sub },
  });
  return Boolean(link);
}

/** True only if [user] is the ACTIVE substitute teacher for [classId] on
 * [date] — i.e. there's an AttendanceAssignment row for that (class, date)
 * with status='active' and substitute_teacher_id === user.sub. Consumed
 * additively by attendance.ts's GET/PUT alongside the existing
 * teachesClass()/isAdminWithPermission() checks; being merely "free" during
 * that period does NOT satisfy this — only a live assignment does (spec
 * section 2's "free does not imply authorized"). */
export async function isActiveSubstituteFor(user: AuthUser, classId: string, date: Date): Promise<boolean> {
  const row = await db.attendanceAssignment.findUnique({
    where: { class_id_assignment_date: { class_id: classId, assignment_date: date } },
  });
  return Boolean(row && row.status === 'active' && row.substitute_teacher_id === user.sub);
}

/** Mirrors teaches_class() OR guardian_of_student() combos used repeatedly
 * across the original policies: "teacher of this class, or guardian of a
 * student in it". */
export async function teachesOrGuardianOfClass(user: AuthUser, classId: string): Promise<boolean> {
  if (await teachesClass(user, classId)) return true;
  const link = await db.studentGuardian.findFirst({
    where: { guardian_id: user.sub, student: { class_id: classId } },
  });
  return Boolean(link);
}

/** The exact class-visibility predicate shared by classes_select,
 * homework_select, timetable_select, exams_select, online_tests_select and
 * students_select: admin sees every class; a teacher sees classes they're
 * assigned to, are incharge of, or currently hold an ACTIVE substitute
 * assignment for (added for automatic substitute assignment — without this,
 * a substitute could authenticate for attendance GET/PUT via
 * isActiveSubstituteFor() but couldn't see the class's own student roster,
 * which the Flutter attendance screen needs to render); a parent sees
 * classes containing one of their children. */
export async function scopedClassIds(user: AuthUser): Promise<string[] | 'all'> {
  if (isAdmin(user)) return 'all';
  if (user.role === 'teacher') {
    const [assigned, incharge, substituting] = await Promise.all([
      db.teacherClassSubject.findMany({ where: { teacher_id: user.sub }, select: { class_id: true } }),
      db.class.findMany({ where: { incharge_teacher_id: user.sub }, select: { id: true } }),
      db.attendanceAssignment.findMany({
        where: { substitute_teacher_id: user.sub, status: 'active' },
        select: { class_id: true },
      }),
    ]);
    return Array.from(
      new Set([...assigned.map((a) => a.class_id), ...incharge.map((c) => c.id), ...substituting.map((s) => s.class_id)])
    );
  }
  const links = await db.studentGuardian.findMany({
    where: { guardian_id: user.sub },
    select: { student: { select: { class_id: true } } },
  });
  return Array.from(new Set(links.map((l) => l.student.class_id)));
}

/** The exact student-visibility predicate shared by students_select and
 * friends: admin sees the whole school; a teacher sees students in classes
 * they teach; a parent sees only their own linked children. */
export async function scopedStudentIds(user: AuthUser): Promise<string[] | 'all'> {
  if (isAdmin(user)) return 'all';
  if (user.role === 'teacher') {
    const classIds = await scopedClassIds(user);
    if (classIds === 'all') return 'all';
    const students = await db.student.findMany({ where: { class_id: { in: classIds } }, select: { id: true } });
    return students.map((s) => s.id);
  }
  const links = await db.studentGuardian.findMany({ where: { guardian_id: user.sub }, select: { student_id: true } });
  return links.map((l) => l.student_id);
}
