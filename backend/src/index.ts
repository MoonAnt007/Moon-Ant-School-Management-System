import 'dotenv/config';
import path from 'path';
import express from 'express';
import cors from 'cors';
import { ApiError } from './lib/errors';

import { authRouter } from './routes/auth';
import { schoolsRouter } from './routes/schools';
import { subjectsRouter } from './routes/subjects';
import { profilesRouter } from './routes/profiles';
import { classesRouter } from './routes/classes';
import { teacherClassSubjectsRouter } from './routes/teacherClassSubjects';
import { studentsRouter } from './routes/students';
import { bannersRouter } from './routes/banners';
import { newsEventsRouter } from './routes/newsEvents';
import { calendarEventsRouter } from './routes/calendarEvents';
import { notificationsRouter } from './routes/notifications';
import { leaveRequestsRouter } from './routes/leaveRequests';
import { chatRouter } from './routes/chat';
import { homeworkRouter } from './routes/homework';
import { timetableSlotsRouter } from './routes/timetableSlots';
import { marksRouter } from './routes/marks';
import { feeStructuresRouter } from './routes/feeStructures';
import { feeInvoicesRouter } from './routes/feeInvoices';
import { transportRoutesRouter, studentTransportRouter } from './routes/transport';
import { onlineTestsRouter } from './routes/onlineTests';
import { attendanceRouter } from './routes/attendance';
import { attendanceReportsRouter } from './routes/attendanceReports';
import { teacherAbsencesRouter } from './routes/teacherAbsences';
import { attendanceAssignmentsRouter } from './routes/attendanceAssignments';
import { remarksRouter } from './routes/remarks';
import { adminRouter } from './routes/admin';
import { platformSchoolsRouter } from './routes/platformSchools';
import { platformAdminsRouter } from './routes/platformAdmins';
import { platformAuditRouter } from './routes/platformAudit';
import { platformSettingsRouter } from './routes/platformSettings';

const app = express();
app.use(cors());
app.use(express.json());

app.get('/health', (_req, res) => res.json({ ok: true }));

// Temporary: serves the shareable test-build APK for testers to download
// directly from a phone browser via the tunnel URL.
app.use('/download', express.static(path.join(__dirname, '../../apk_share')));

app.use('/auth', authRouter);
app.use('/schools', schoolsRouter);
app.use('/subjects', subjectsRouter);
app.use('/profiles', profilesRouter);
app.use('/classes', classesRouter);
app.use('/teacher-class-subjects', teacherClassSubjectsRouter);
app.use('/students', studentsRouter);
app.use('/banners', bannersRouter);
app.use('/news-events', newsEventsRouter);
app.use('/calendar-events', calendarEventsRouter);
app.use('/notifications', notificationsRouter);
app.use('/leave-requests', leaveRequestsRouter);
app.use('/chat', chatRouter);
app.use('/homework', homeworkRouter);
app.use('/timetable-slots', timetableSlotsRouter);
app.use('/marks', marksRouter);
app.use('/fee-structures', feeStructuresRouter);
app.use('/fee-invoices', feeInvoicesRouter);
app.use('/transport-routes', transportRoutesRouter);
app.use('/student-transport', studentTransportRouter);
app.use('/online-tests', onlineTestsRouter);
app.use('/attendance', attendanceRouter);
app.use('/attendance-reports', attendanceReportsRouter);
app.use('/teacher-absences', teacherAbsencesRouter);
app.use('/attendance-assignments', attendanceAssignmentsRouter);
app.use('/remarks', remarksRouter);
app.use('/admin', adminRouter);
app.use('/platform/schools', platformSchoolsRouter);
app.use('/platform/admins', platformAdminsRouter);
app.use('/platform/audit-logs', platformAuditRouter);
app.use('/platform/settings', platformSettingsRouter);

// eslint-disable-next-line @typescript-eslint/no-unused-vars
app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  if (err instanceof ApiError) {
    return res.status(err.status).json({ error: err.message });
  }
  console.error(err);
  res.status(500).json({ error: 'internal server error' });
});

const port = Number(process.env.PORT) || 4000;
app.listen(port, () => {
  console.log(`Moon Ant School backend listening on http://localhost:${port}`);
});
