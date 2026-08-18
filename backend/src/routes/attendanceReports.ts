import { Router } from 'express';
import { z } from 'zod';
import { db } from '../db';
import { denyPlatformAdmin, isInchargeOfClass, requireAuth } from '../lib/authz';
import { badRequest, forbidden, notFound } from '../lib/errors';
import { drawTable, fetchLogoBuffer, newAttendanceReportDoc, stampPageNumbers, PdfColumn } from '../lib/pdf';

export const attendanceReportsRouter = Router();
attendanceReportsRouter.use(requireAuth);
attendanceReportsRouter.use(denyPlatformAdmin);

const querySchema = z.object({
  class_id: z.string().uuid(),
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'from must be YYYY-MM-DD'),
  to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'to must be YYYY-MM-DD'),
  mode: z.enum(['summary', 'detailed']).default('summary'),
});

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
function formatDate(d: Date): string {
  return `${String(d.getUTCDate()).padStart(2, '0')}-${MONTHS[d.getUTCMonth()]}-${d.getUTCFullYear()}`;
}
function daysBetweenInclusive(a: Date, b: Date): number {
  return Math.round((b.getTime() - a.getTime()) / (24 * 60 * 60 * 1000)) + 1;
}
function sanitizeFilenamePart(s: string): string {
  return s.replace(/[^a-zA-Z0-9-]+/g, '_').replace(/_+/g, '_').replace(/^_|_$/g, '');
}

// Class-incharge-only attendance PDF report (spec: "Attendance PDF
// Download"). Deliberately teacher-only — an admin's own reporting (if any)
// is untouched, and this never accepts a class_id the caller isn't the
// incharge of, checked server-side regardless of what the frontend shows.
attendanceReportsRouter.get('/pdf', async (req, res, next) => {
  try {
    const query = querySchema.parse(req.query);

    if (req.user!.role !== 'teacher') return next(forbidden('only a class-incharge teacher can download this report'));
    if (!(await isInchargeOfClass(req.user!, query.class_id))) {
      return next(forbidden('you are not the class-incharge of this class'));
    }

    const from = new Date(`${query.from}T00:00:00Z`);
    const to = new Date(`${query.to}T00:00:00Z`);
    if (from > to) return next(badRequest('from date must be on or before the to date'));
    if (daysBetweenInclusive(from, to) > 366) return next(badRequest('date range cannot exceed 366 days'));

    const klass = await db.class.findUnique({
      where: { id: query.class_id },
      include: { school: true, incharge_teacher: true },
    });
    if (!klass || klass.school_id !== req.user!.schoolId!) return next(notFound());

    const students = await db.student.findMany({
      where: { class_id: query.class_id, is_active: true },
      orderBy: { roll_no: 'asc' },
    });
    const studentIds = students.map((s) => s.id);

    const records = studentIds.length
      ? await db.attendanceRecord.findMany({
          where: { student_id: { in: studentIds }, attendance_date: { gte: from, lte: to } },
          orderBy: [{ attendance_date: 'asc' }],
        })
      : [];

    if (records.length === 0) {
      return next(notFound('No attendance records found for the selected period.'));
    }

    const leaveRequests = studentIds.length
      ? await db.leaveRequest.findMany({
          where: { student_id: { in: studentIds }, status: 'approved', from_date: { lte: to }, to_date: { gte: from } },
        })
      : [];
    const leaveDaysByStudent = new Map<string, number>();
    for (const lr of leaveRequests) {
      const overlapStart = lr.from_date > from ? lr.from_date : from;
      const overlapEnd = lr.to_date < to ? lr.to_date : to;
      if (overlapStart > overlapEnd) continue;
      const days = daysBetweenInclusive(overlapStart, overlapEnd);
      leaveDaysByStudent.set(lr.student_id, (leaveDaysByStudent.get(lr.student_id) ?? 0) + days);
    }

    const recordsByStudent = new Map<string, { present: number; absent: number }>();
    for (const r of records) {
      const bucket = recordsByStudent.get(r.student_id) ?? { present: 0, absent: 0 };
      if (r.status === 'present') bucket.present++;
      else bucket.absent++;
      recordsByStudent.set(r.student_id, bucket);
    }

    // isInchargeOfClass already confirmed req.user is klass.incharge_teacher_id.
    const teacherName = klass.incharge_teacher?.name ?? '';
    const periodLabel = `${formatDate(from)} to ${formatDate(to)}`;
    const classLabel = `${klass.name} - ${klass.section}`;

    const doc = newAttendanceReportDoc();
    const chunks: Buffer[] = [];
    doc.on('data', (c) => chunks.push(c));
    const finished = new Promise<Buffer>((resolve) => doc.on('end', () => resolve(Buffer.concat(chunks))));

    const logoBuffer = await fetchLogoBuffer(klass.school.logo_url);

    function drawReportHeader(): number {
      let y = doc.page.margins.top;
      if (logoBuffer) {
        try {
          doc.image(logoBuffer, doc.page.margins.left, y, { width: 44, height: 44 });
        } catch {
          // Unsupported/corrupt image bytes — skip the logo, never fail the report for it.
        }
      }
      doc
        .font('Helvetica-Bold')
        .fontSize(15)
        .text(klass!.school.name, doc.page.margins.left + (logoBuffer ? 56 : 0), y, {
          width: doc.page.width - doc.page.margins.left - doc.page.margins.right - (logoBuffer ? 56 : 0),
          align: 'center',
        });
      doc.font('Helvetica-Bold').fontSize(11).text('STUDENT ATTENDANCE REPORT', { align: 'center' });
      y = Math.max(doc.y, y + 44) + 10;
      doc.y = y;

      doc.font('Helvetica').fontSize(9.5);
      const infoLines = [
        `Academic Year : ${klass!.academic_year}`,
        `Class         : ${klass!.name}`,
        `Section       : ${klass!.section}`,
        `Class In-Charge: ${teacherName || '-'}`,
        `Period        : ${periodLabel}`,
        `Generated On  : ${formatDate(new Date())}`,
      ];
      for (const line of infoLines) doc.text(line);
      doc.moveDown(0.5);
      return doc.y;
    }

    drawReportHeader();

    if (query.mode === 'summary') {
      const columns: PdfColumn[] = [
        { header: 'S.No', width: 32, align: 'center' },
        { header: 'Student Name', width: 168, align: 'left' },
        { header: 'Roll No', width: 66, align: 'center' },
        { header: 'Present', width: 58, align: 'right' },
        { header: 'Absent', width: 58, align: 'right' },
        { header: 'Leave', width: 55, align: 'right' },
        { header: 'Attendance %', width: 78, align: 'right' },
      ];
      const rows = students.map((s, i) => {
        const bucket = recordsByStudent.get(s.id) ?? { present: 0, absent: 0 };
        const leave = leaveDaysByStudent.get(s.id) ?? 0;
        const applicable = bucket.present + bucket.absent;
        const pct = applicable === 0 ? 0 : Math.round((bucket.present / applicable) * 1000) / 10;
        return [
          String(i + 1),
          s.name,
          s.roll_no,
          String(bucket.present),
          String(bucket.absent),
          String(leave),
          applicable === 0 ? '-' : `${pct}%`,
        ];
      });
      drawTable(doc, columns, rows, { afterPageBreak: drawReportHeader });
    } else {
      const columns: PdfColumn[] = [
        { header: 'Date', width: 90, align: 'left' },
        { header: 'Student Name', width: 210, align: 'left' },
        { header: 'Roll No', width: 70, align: 'center' },
        { header: 'Status', width: 90, align: 'center' },
      ];
      const studentById = new Map(students.map((s) => [s.id, s]));
      const rows = records
        .slice()
        .sort((a, b) => {
          const dateDiff = a.attendance_date.getTime() - b.attendance_date.getTime();
          if (dateDiff !== 0) return dateDiff;
          const sa = studentById.get(a.student_id)?.roll_no ?? '';
          const sb = studentById.get(b.student_id)?.roll_no ?? '';
          return sa.localeCompare(sb);
        })
        .map((r) => {
          const student = studentById.get(r.student_id);
          return [
            formatDate(r.attendance_date),
            student?.name ?? '-',
            student?.roll_no ?? '-',
            r.status === 'present' ? 'Present' : 'Absent',
          ];
        });
      drawTable(doc, columns, rows, { afterPageBreak: drawReportHeader });
    }

    stampPageNumbers(doc);
    doc.end();

    const pdfBuffer = await finished;
    const filenameBase = `${sanitizeFilenamePart(classLabel)}_Attendance_${sanitizeFilenamePart(
      query.from,
    )}_to_${sanitizeFilenamePart(query.to)}`;
    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', `attachment; filename="${filenameBase}.pdf"`);
    res.send(pdfBuffer);
  } catch (err) {
    if (err instanceof z.ZodError) return next(badRequest(err.message));
    next(err);
  }
});
