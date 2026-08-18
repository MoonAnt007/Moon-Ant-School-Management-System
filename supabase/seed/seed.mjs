// Seeds a fresh Supabase project with demo data for Moon Ant School,
// ported 1:1 from the Flutter app's old lib/data/mock_repository.dart.
//
// Run schema.sql in the Supabase SQL editor FIRST, then:
//   cd supabase/seed
//   npm install
//   cp .env.example .env   (fill in SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY
//                            from Project Settings > API — the service_role
//                            key, never the anon key, and never commit it)
//   npm run seed
//
// Every seeded account uses the password below — change it after logging in
// via Profile > Change Password. This script is for demo/dev data only.

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = process.env.SUPABASE_URL;
const SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const DEMO_PASSWORD = 'MoonAnt@2026';
const SCHOOL_SLUG = 'moonant';

if (!SUPABASE_URL || !SERVICE_ROLE_KEY) {
  console.error('Missing SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY — copy .env.example to .env and fill it in.');
  process.exit(1);
}

const db = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

function digits(phone) {
  return phone.replace(/\D/g, '').slice(-10);
}

function authEmailFor(phone) {
  return `u${digits(phone)}@${SCHOOL_SLUG}.accounts.internal`;
}

async function insertOne(table, row) {
  const { data, error } = await db.from(table).insert(row).select().single();
  if (error) throw new Error(`insert into ${table} failed: ${error.message}`);
  return data;
}

async function insertMany(table, rows) {
  const { data, error } = await db.from(table).insert(rows).select();
  if (error) throw new Error(`insert into ${table} failed: ${error.message}`);
  return data;
}

/** Creates a real Supabase Auth user + matching profiles row. Returns the profile id. */
async function createAccount({ schoolId, role, name, phone, designation, subjectId, contactEmail }) {
  const email = authEmailFor(phone);
  const { data: created, error: authError } = await db.auth.admin.createUser({
    email,
    password: DEMO_PASSWORD,
    email_confirm: true,
    user_metadata: { name, role },
  });
  if (authError) throw new Error(`auth.createUser failed for ${name} (${email}): ${authError.message}`);

  await insertOne('profiles', {
    id: created.user.id,
    school_id: schoolId,
    role,
    name,
    phone: digits(phone),
    auth_email: email,
    contact_email: contactEmail ?? null,
    designation: designation ?? null,
    subject_id: subjectId ?? null,
  });
  return created.user.id;
}

async function main() {
  console.log('Seeding school + subjects + classes...');
  const school = await insertOne('schools', { name: 'Moon Ant School', slug: SCHOOL_SLUG });
  const schoolId = school.id;

  const subjectNames = ['Mathematics', 'Science', 'English', 'Social Science', 'Tamil', 'Computer Science'];
  const subjects = await insertMany('subjects', subjectNames.map((name) => ({ school_id: schoolId, name })));
  const subjectId = Object.fromEntries(subjects.map((s) => [s.name, s.id]));

  const academicYear = '2026-27';
  const classRows = await insertMany('classes', [
    { school_id: schoolId, name: 'VIII', section: 'A', academic_year: academicYear },
    { school_id: schoolId, name: 'VII', section: 'B', academic_year: academicYear },
    { school_id: schoolId, name: 'IX', section: 'A', academic_year: academicYear },
  ]);
  const classId = {
    'VIII-A': classRows.find((c) => c.name === 'VIII').id,
    'VII-B': classRows.find((c) => c.name === 'VII').id,
    'IX-A': classRows.find((c) => c.name === 'IX').id,
  };

  console.log('Seeding students...');
  const studentDefs = [
    { name: 'Alan Vishal E', klass: 'VIII-A', rollNo: '1101', regNo: '6505', fatherName: 'Elumalai', motherName: 'Durga', dob: '2012-05-13', address: 'C-2 First Cross, Thillainagar, Trichy - 620018', fatherPhone: '9558037987' },
    { name: 'Irfhan A', klass: 'VIII-A', rollNo: '1102', regNo: '6530', fatherName: 'Ahmed', motherName: 'Fathima', dob: '2012-07-02', address: 'Anna Nagar, Trichy', fatherPhone: '9876543210' },
    { name: 'Justin Jeeva F', klass: 'VIII-A', rollNo: '1103', regNo: '6542', fatherName: 'Francis', motherName: 'Mary', dob: '2012-01-21', address: 'Srirangam, Trichy', fatherPhone: '9944556677' },
    { name: 'Lakshan Ainans', klass: 'VIII-A', rollNo: '1104', regNo: '6614', fatherName: 'Ainans Raj', motherName: 'Priya', dob: '2012-09-09', address: 'K.K Nagar, Trichy', fatherPhone: '9345671234' },
    { name: 'Sree Adesvaran G', klass: 'VIII-A', rollNo: '1105', regNo: '6643', fatherName: 'Ganesan', motherName: 'Kalyani', dob: '2012-03-17', address: 'Woraiyur, Trichy', fatherPhone: '9788112233' },
    { name: 'Jones Joshua F', klass: 'VIII-A', rollNo: '1106', regNo: '6506', fatherName: 'Felix', motherName: 'Grace', dob: '2012-11-30', address: 'Cantonment, Trichy', fatherPhone: '9600112244' },
    { name: 'Meera Krishnan', klass: 'VII-B', rollNo: '1201', regNo: '7011', fatherName: 'Krishnan Nair', motherName: 'Anitha', dob: '2013-04-08', address: 'Salai Road, Trichy', fatherPhone: '9887766554' },
    { name: 'Arjun Dev', klass: 'VII-B', rollNo: '1202', regNo: '7012', fatherName: 'Devarajan', motherName: 'Sumathi', dob: '2013-08-22', address: 'Puthur, Trichy', fatherPhone: '9776655443' },
    { name: 'Divya Sree', klass: 'IX-A', rollNo: '1301', regNo: '7501', fatherName: 'Balasubramanian', motherName: 'Revathi', dob: '2011-02-14', address: 'Edamalaipatti Pudur, Trichy', fatherPhone: '9665544332' },
    { name: 'Kishore M', klass: 'IX-A', rollNo: '1302', regNo: '7502', fatherName: 'Manickam', motherName: 'Vasanthi', dob: '2011-06-30', address: 'Golden Rock, Trichy', fatherPhone: '9554433221' },
  ];
  const students = await insertMany('students', studentDefs.map((s) => ({
    school_id: schoolId,
    class_id: classId[s.klass],
    name: s.name,
    roll_no: s.rollNo,
    reg_no: s.regNo,
    father_name: s.fatherName,
    mother_name: s.motherName,
    dob: s.dob,
    address: s.address,
    father_phone: s.fatherPhone,
  })));
  const studentByName = Object.fromEntries(students.map((s) => [s.name, s]));
  const primaryStudent = studentByName['Alan Vishal E'];

  console.log('Creating staff accounts...');
  const adminId = await createAccount({
    schoolId, role: 'admin', name: 'Dr. Ramesh Iyer', phone: '9000000001', contactEmail: 'principal@moonant.in', designation: 'Principal / Correspondent',
  });
  const teacherDefs = [
    { name: 'Kavitha Ramesh', phone: '9845012301', email: 'kavitha.teacher@moonant.in', subject: 'Mathematics', designation: 'Senior Teacher', incharge: 'VIII-A' },
    { name: 'Suresh Kumar', phone: '9845012302', email: 'suresh.kumar@moonant.in', subject: 'Science', designation: 'Senior Teacher', incharge: 'VII-B' },
    { name: 'Priya Natarajan', phone: '9845012303', email: 'priya.natarajan@moonant.in', subject: 'English', designation: 'Teacher', incharge: null },
    { name: 'Karthik Subramani', phone: '9845012304', email: 'karthik.s@moonant.in', subject: 'Social Science', designation: 'Teacher', incharge: 'IX-A' },
    { name: 'Latha Devi', phone: '9845012305', email: 'latha.devi@moonant.in', subject: 'Tamil', designation: 'Teacher', incharge: null },
    { name: 'Arun Kumar', phone: '9845012306', email: 'arun.kumar@moonant.in', subject: 'Computer Science', designation: 'Teacher', incharge: null },
  ];
  const teacherId = {};
  for (const t of teacherDefs) {
    teacherId[t.name] = await createAccount({
      schoolId, role: 'teacher', name: t.name, phone: t.phone, contactEmail: t.email, designation: t.designation, subjectId: subjectId[t.subject],
    });
  }

  // Every seeded teacher teaches their subject in all three classes — matches
  // the timetable data below, where each subject is taught school-wide by one teacher.
  const allClassIds = Object.values(classId);
  await insertMany('teacher_class_subjects', teacherDefs.flatMap((t) =>
    allClassIds.map((cid) => ({ teacher_id: teacherId[t.name], class_id: cid, subject_id: subjectId[t.subject] }))
  ));

  for (const t of teacherDefs) {
    if (t.incharge) {
      const { error } = await db.from('classes').update({ incharge_teacher_id: teacherId[t.name] }).eq('id', classId[t.incharge]);
      if (error) throw new Error(`failed to set incharge for ${t.incharge}: ${error.message}`);
    }
  }

  console.log('Creating parent accounts...');
  for (const s of studentDefs) {
    const parentId = await createAccount({
      schoolId, role: 'parent', name: s.fatherName, phone: s.fatherPhone, designation: 'Parent',
    });
    await insertOne('student_guardians', {
      student_id: studentByName[s.name].id, guardian_id: parentId, relationship: 'father', is_primary: true,
    });
  }
  // Re-fetch the primary student's guardian for use in chat/leave seeding below.
  const { data: primaryGuardianLink } = await db
    .from('student_guardians').select('guardian_id').eq('student_id', primaryStudent.id).single();
  const primaryParentId = primaryGuardianLink.guardian_id;

  console.log('Seeding banners, news/events, calendar...');
  await insertMany('banners', [
    { school_id: schoolId, title: 'Annual Day', description: "You grow up so fast in high school. It's not something you wait for, it just kind of happens. One day you'll look back and smile.", gradient_start_hex: '#6B4C3A', gradient_end_hex: '#3D2B22', sort_order: 0 },
    { school_id: schoolId, title: 'Sports Day', description: "Hard work beats talent when talent doesn't work hard. Run when you can, walk if you have to, crawl if you must — just never give up.", gradient_start_hex: '#1F7A6C', gradient_end_hex: '#12463D', sort_order: 1 },
    { school_id: schoolId, title: 'Science Exhibition', description: 'Our young scientists showcased 40+ working models this year, from hydraulic lifts to solar chargers.', gradient_start_hex: '#2C5DA8', gradient_end_hex: '#16305A', sort_order: 2 },
  ]);

  await insertMany('news_events', [
    { school_id: schoolId, title: 'Annual Sports Day 2026', event_date: '2026-08-20', category: 'event', description: 'Join us for a full day of athletics, relay races and prize distribution at the main ground.', created_by: adminId },
    { school_id: schoolId, title: 'Independence Day Celebration', event_date: '2026-08-15', category: 'event', description: 'Flag hoisting at 8 AM followed by cultural performances by students.', created_by: adminId },
    { school_id: schoolId, title: 'New Uniform Vendor Announced', event_date: '2026-08-05', category: 'news', description: 'Uniforms are now available at the school store from Monday to Friday, 9 AM - 4 PM.', created_by: adminId },
    { school_id: schoolId, title: 'Science Exhibition Results', event_date: '2026-07-28', category: 'news', description: 'Congratulations to Class IX - B for winning the Best Innovation award.', created_by: adminId },
  ]);

  await insertMany('calendar_events', [
    { school_id: schoolId, event_date: '2026-08-15', title: 'Independence Day', type: 'holiday', created_by: adminId },
    { school_id: schoolId, event_date: '2026-08-20', title: 'Annual Sports Day', type: 'event', created_by: adminId },
    { school_id: schoolId, event_date: '2026-08-25', title: 'Unit Test - Term 2', type: 'exam', created_by: adminId },
    { school_id: schoolId, event_date: '2026-08-29', title: 'PTA Meeting', type: 'event', created_by: adminId },
  ]);

  console.log('Seeding notifications...');
  await insertMany('notifications', [
    { school_id: schoolId, title: 'Fee Reminder', message: 'Term 2 fees are due on 15th August. Please pay at the earliest.', audience_type: 'school', created_by: adminId },
    { school_id: schoolId, title: 'Holiday Notice', message: 'School will remain closed on 15th August for Independence Day.', audience_type: 'school', created_by: adminId },
    { school_id: schoolId, title: 'PTA Meeting', message: 'Parent-Teacher meeting scheduled for Class VIII on Saturday, 10 AM.', audience_type: 'class', audience_class_id: classId['VIII-A'], created_by: teacherId['Kavitha Ramesh'] },
    { school_id: schoolId, title: 'Homework Uploaded', message: 'New Mathematics homework has been uploaded for Class VIII - A.', audience_type: 'class', audience_class_id: classId['VIII-A'], created_by: teacherId['Kavitha Ramesh'] },
  ]);

  console.log('Seeding timetable...');
  const timetableByClass = {
    'VIII-A': [
      ['09:00', '09:45', 'Mathematics', 'Kavitha Ramesh'], ['09:45', '10:30', 'Science', 'Suresh Kumar'],
      ['10:30', '10:45', null, null, 'Break'], ['10:45', '11:30', 'English', 'Priya Natarajan'],
      ['11:30', '12:15', 'Social Science', 'Karthik Subramani'], ['12:15', '13:00', null, null, 'Lunch'],
      ['13:00', '13:45', 'Tamil', 'Latha Devi'], ['13:45', '14:30', 'Computer Science', 'Arun Kumar'],
    ],
    'VII-B': [
      ['09:00', '09:45', 'Science', 'Suresh Kumar'], ['09:45', '10:30', 'Tamil', 'Latha Devi'],
      ['10:30', '10:45', null, null, 'Break'], ['10:45', '11:30', 'Mathematics', 'Kavitha Ramesh'],
      ['11:30', '12:15', 'English', 'Priya Natarajan'], ['12:15', '13:00', null, null, 'Lunch'],
      ['13:00', '13:45', 'Social Science', 'Karthik Subramani'], ['13:45', '14:30', 'Computer Science', 'Arun Kumar'],
    ],
    'IX-A': [
      ['09:00', '09:45', 'Social Science', 'Karthik Subramani'], ['09:45', '10:30', 'English', 'Priya Natarajan'],
      ['10:30', '10:45', null, null, 'Break'], ['10:45', '11:30', 'Science', 'Suresh Kumar'],
      ['11:30', '12:15', 'Mathematics', 'Kavitha Ramesh'], ['12:15', '13:00', null, null, 'Lunch'],
      ['13:00', '13:45', 'Computer Science', 'Arun Kumar'], ['13:45', '14:30', 'Tamil', 'Latha Devi'],
    ],
  };
  await insertMany('timetable_slots', Object.entries(timetableByClass).flatMap(([klass, slots]) =>
    slots.map(([start, end, subject, teacher, label], i) => ({
      class_id: classId[klass],
      start_time: start,
      end_time: end,
      subject_id: subject ? subjectId[subject] : null,
      teacher_id: teacher ? teacherId[teacher] : null,
      label: label ?? null,
      sort_order: i,
    }))
  ));

  console.log('Seeding homework...');
  const homeworkRows = await insertMany('homework', [
    { class_id: classId['VIII-A'], subject_id: subjectId['Mathematics'], assigned_by: teacherId['Kavitha Ramesh'], due_date: '2026-08-06', description: 'Complete exercise 5.2, questions 1 to 10 in the notebook.' },
    { class_id: classId['VIII-A'], subject_id: subjectId['Science'], assigned_by: teacherId['Suresh Kumar'], due_date: '2026-08-05', description: 'Prepare a short note on the water cycle with a labeled diagram.' },
    { class_id: classId['VIII-A'], subject_id: subjectId['English'], assigned_by: teacherId['Priya Natarajan'], due_date: '2026-08-04', description: 'Write an essay on "My Favourite Season" in about 150 words.' },
  ]);
  // homework insert fans out one homework_completions row per VIII-A student automatically.
  // Mark the Science and English homework complete for the primary demo student.
  for (const hw of homeworkRows.slice(1)) {
    await db.from('homework_completions').update({ is_completed: true, completed_at: new Date().toISOString() })
      .eq('homework_id', hw.id).eq('student_id', primaryStudent.id);
  }

  console.log('Seeding exam + marks...');
  const exam = await insertOne('exams', { school_id: schoolId, class_id: classId['VIII-A'], name: 'Term 1 Exam', term: 'Term 1', academic_year: academicYear, exam_date: '2026-06-10' });
  await insertMany('marks', [
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Mathematics'], marks_obtained: 92, total_marks: 100, grade: 'A+', entered_by: teacherId['Kavitha Ramesh'] },
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Science'], marks_obtained: 85, total_marks: 100, grade: 'A', entered_by: teacherId['Suresh Kumar'] },
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['English'], marks_obtained: 78, total_marks: 100, grade: 'B+', entered_by: teacherId['Priya Natarajan'] },
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Social Science'], marks_obtained: 88, total_marks: 100, grade: 'A', entered_by: teacherId['Karthik Subramani'] },
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Tamil'], marks_obtained: 91, total_marks: 100, grade: 'A+', entered_by: teacherId['Latha Devi'] },
    { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Computer Science'], marks_obtained: 95, total_marks: 100, grade: 'A+', entered_by: teacherId['Arun Kumar'] },
  ]);

  console.log('Seeding fees...');
  const feeStructures = await insertMany('fee_structures', [
    { school_id: schoolId, class_id: classId['VIII-A'], term: 'Term 1', academic_year: academicYear, total_amount: 31500, due_date: '2026-06-15' },
    { school_id: schoolId, class_id: classId['VIII-A'], term: 'Term 2', academic_year: academicYear, total_amount: 31500, due_date: '2026-08-15' },
  ]);
  const invoices = await insertMany('fee_invoices', feeStructures.map((fs) => ({
    student_id: primaryStudent.id, fee_structure_id: fs.id, total_amount: fs.total_amount, due_date: fs.due_date,
  })));
  const term1Invoice = invoices.find((i) => i.due_date === '2026-06-15');
  // The pay_fee() RPC checks auth.uid(), which is null for a service-role
  // (no-session) client — insert directly instead; the service role bypasses RLS.
  await insertOne('fee_payments', { invoice_id: term1Invoice.id, amount: 31500, method: 'seed', transaction_ref: 'SEED-TERM1', recorded_by: adminId });

  console.log('Seeding transport...');
  const route = await insertOne('transport_routes', { school_id: schoolId, route_no: 'Route 07', vehicle_no: 'TN 45 AX 3321', driver_name: 'Mr. Ravindran', driver_phone: '9876501234' });
  await insertMany('student_transport', students
    .filter((s) => s.class_id === classId['VIII-A'])
    .map((s) => ({ student_id: s.id, route_id: route.id, pickup_point: 'Thillainagar Junction', pickup_time: '07:20' })));

  console.log('Seeding online tests...');
  const tests = await insertMany('online_tests', [
    { class_id: classId['VIII-A'], subject_id: subjectId['Mathematics'], title: 'Mathematics Unit Test 1', test_date: '2026-07-20', duration_minutes: 30, total_marks: 20, created_by: teacherId['Kavitha Ramesh'] },
    { class_id: classId['VIII-A'], subject_id: subjectId['Science'], title: 'Science Quiz - Chapter 4', test_date: '2026-08-10', duration_minutes: 20, total_marks: 15, created_by: teacherId['Suresh Kumar'] },
    { class_id: classId['VIII-A'], subject_id: subjectId['English'], title: 'English Grammar Test', test_date: '2026-08-14', duration_minutes: 25, total_marks: 25, created_by: teacherId['Priya Natarajan'] },
  ]);
  await insertOne('online_test_scores', {
    test_id: tests.find((t) => t.title === 'Mathematics Unit Test 1').id, student_id: primaryStudent.id, score_obtained: 18, submitted_at: new Date().toISOString(),
  });

  console.log('Seeding remarks...');
  await insertMany('remarks', [
    { student_id: primaryStudent.id, teacher_id: teacherId['Kavitha Ramesh'], remark: 'Shows excellent leadership during group activities.', type: 'positive', remark_date: '2026-08-01' },
    { student_id: studentByName['Irfhan A'].id, teacher_id: teacherId['Kavitha Ramesh'], remark: 'Needs to focus more during Mathematics class.', type: 'needs_improvement', remark_date: '2026-07-28' },
  ]);

  console.log('Seeding leave requests...');
  const leaves = await insertMany('leave_requests', [
    { student_id: primaryStudent.id, requested_by: primaryParentId, from_date: '2026-08-10', to_date: '2026-08-11', reason: 'Family function' },
    { student_id: primaryStudent.id, requested_by: primaryParentId, from_date: '2026-07-02', to_date: '2026-07-02', reason: 'Fever' },
  ]);
  for (const l of leaves) {
    await db.from('leave_requests').update({ status: 'approved', reviewed_by: teacherId['Kavitha Ramesh'], reviewed_at: new Date().toISOString() }).eq('id', l.id);
  }

  console.log('Seeding chat...');
  const thread1 = await insertOne('chat_threads', { school_id: schoolId });
  await insertMany('chat_participants', [
    { thread_id: thread1.id, profile_id: primaryParentId },
    { thread_id: thread1.id, profile_id: teacherId['Kavitha Ramesh'] },
  ]);
  await insertMany('chat_messages', [
    { thread_id: thread1.id, sender_id: teacherId['Kavitha Ramesh'], body: 'Good morning! Alan did great in the quiz today.' },
    { thread_id: thread1.id, sender_id: primaryParentId, body: 'That is wonderful to hear, thank you!' },
  ]);
  const thread2 = await insertOne('chat_threads', { school_id: schoolId });
  await insertMany('chat_participants', [
    { thread_id: thread2.id, profile_id: primaryParentId },
    { thread_id: thread2.id, profile_id: adminId },
  ]);
  await insertMany('chat_messages', [
    { thread_id: thread2.id, sender_id: adminId, body: 'Your fee payment has been received. Thank you.' },
  ]);

  console.log('Seeding today\'s attendance for VIII-A...');
  await insertMany('attendance_records', students
    .filter((s) => s.class_id === classId['VIII-A'])
    .map((s) => ({ student_id: s.id, class_id: classId['VIII-A'], status: 'present', marked_by: teacherId['Kavitha Ramesh'] })));

  console.log('\nDone. Every seeded account uses the password: ' + DEMO_PASSWORD);
  console.log('School name to enter at login: Moon Ant School (slug: ' + SCHOOL_SLUG + ')');
  console.log('Try admin phone 9000000001, teacher phone 9845012301 (Kavitha Ramesh), or parent phone 9558037987 (Alan Vishal\'s father).');
}

main().catch((err) => {
  console.error('\nSeed failed:', err.message);
  process.exit(1);
});
