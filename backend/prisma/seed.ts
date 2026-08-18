// Seeds a fresh database with demo data for Moon Ant School — ported 1:1
// from supabase/seed/seed.mjs so the app's existing demo login instructions
// keep working (admin 9000000001, teacher 9000000002, parent 9000000003,
// password MoonAnt@2026 for everyone).
import bcrypt from 'bcryptjs';
import { PrismaClient } from '@prisma/client';

const db = new PrismaClient();
const DEMO_PASSWORD = 'MoonAnt@2026';
const SCHOOL_SLUG = 'moonant';

function digits(phone: string): string {
  return phone.replace(/\D/g, '').slice(-10);
}

async function createAccount(opts: {
  schoolId: string;
  role: 'admin' | 'teacher' | 'parent';
  name: string;
  phone: string;
  designation?: string | null;
  subjectId?: string | null;
  contactEmail?: string | null;
  passwordHash: string;
}): Promise<string> {
  const profile = await db.profile.create({
    data: {
      school_id: opts.schoolId,
      role: opts.role,
      name: opts.name,
      phone: digits(opts.phone),
      password_hash: opts.passwordHash,
      contact_email: opts.contactEmail ?? null,
      designation: opts.designation ?? null,
      subject_id: opts.subjectId ?? null,
    },
  });
  return profile.id;
}

async function main() {
  const passwordHash = await bcrypt.hash(DEMO_PASSWORD, 10);

  console.log('Seeding school + subjects + classes...');
  const school = await db.school.create({
    data: {
      name: 'Moon Ant School',
      slug: SCHOOL_SLUG,
      code: 'MOONANT',
      email: 'info@moonant.in',
      phone: '9000000000',
      city: 'Tiruchirappalli',
      state: 'Tamil Nadu',
      country: 'India',
      academic_year: '2026-27',
      status: 'active',
    },
  });
  const schoolId = school.id;

  console.log('Creating the platform Super Admin account...');
  await db.platformAdmin.create({
    data: {
      name: 'Platform Super Admin',
      email: 'superadmin@moonant.in',
      phone: digits('9000000009'),
      password_hash: passwordHash,
    },
  });

  const subjectNames = ['Mathematics', 'Science', 'English', 'Social Science', 'Tamil', 'Computer Science'];
  const subjectId: Record<string, string> = {};
  for (const name of subjectNames) {
    const s = await db.subject.create({ data: { school_id: schoolId, name } });
    subjectId[name] = s.id;
  }

  const academicYear = '2026-27';
  const classDefs = [
    { name: 'VIII', section: 'A' },
    { name: 'VII', section: 'B' },
    { name: 'IX', section: 'A' },
  ];
  const classId: Record<string, string> = {};
  for (const c of classDefs) {
    const row = await db.class.create({
      data: { school_id: schoolId, name: c.name, section: c.section, academic_year: academicYear },
    });
    classId[`${c.name}-${c.section}`] = row.id;
  }

  console.log('Seeding students...');
  const studentDefs = [
    { name: 'Alan Vishal E', klass: 'VIII-A', rollNo: '1101', regNo: '6505', fatherName: 'Elumalai', motherName: 'Durga', dob: '2012-05-13', address: 'C-2 First Cross, Thillainagar, Trichy - 620018', fatherPhone: '9000000003' },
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
  const studentByName: Record<string, { id: string; class_id: string }> = {};
  for (const s of studentDefs) {
    const row = await db.student.create({
      data: {
        school_id: schoolId,
        class_id: classId[s.klass],
        name: s.name,
        roll_no: s.rollNo,
        reg_no: s.regNo,
        father_name: s.fatherName,
        mother_name: s.motherName,
        dob: new Date(s.dob),
        address: s.address,
        father_phone: s.fatherPhone,
      },
    });
    studentByName[s.name] = { id: row.id, class_id: row.class_id };
  }
  const primaryStudent = studentByName['Alan Vishal E'];

  console.log('Creating staff accounts...');
  const adminId = await createAccount({
    schoolId, role: 'admin', name: 'Dr. Ramesh Iyer', phone: '9000000001',
    contactEmail: 'principal@moonant.in', designation: 'Principal / Correspondent', passwordHash,
  });

  const teacherDefs = [
    { name: 'Kavitha Ramesh', phone: '9000000002', email: 'kavitha.teacher@moonant.in', subject: 'Mathematics', designation: 'Senior Teacher', incharge: 'VIII-A' },
    { name: 'Suresh Kumar', phone: '9845012302', email: 'suresh.kumar@moonant.in', subject: 'Science', designation: 'Senior Teacher', incharge: 'VII-B' },
    { name: 'Priya Natarajan', phone: '9845012303', email: 'priya.natarajan@moonant.in', subject: 'English', designation: 'Teacher', incharge: null as string | null },
    { name: 'Karthik Subramani', phone: '9845012304', email: 'karthik.s@moonant.in', subject: 'Social Science', designation: 'Teacher', incharge: 'IX-A' },
    { name: 'Latha Devi', phone: '9845012305', email: 'latha.devi@moonant.in', subject: 'Tamil', designation: 'Teacher', incharge: null as string | null },
    { name: 'Arun Kumar', phone: '9845012306', email: 'arun.kumar@moonant.in', subject: 'Computer Science', designation: 'Teacher', incharge: null as string | null },
  ];
  const teacherId: Record<string, string> = {};
  for (const t of teacherDefs) {
    teacherId[t.name] = await createAccount({
      schoolId, role: 'teacher', name: t.name, phone: t.phone, contactEmail: t.email,
      designation: t.designation, subjectId: subjectId[t.subject], passwordHash,
    });
  }

  const allClassIds = Object.values(classId);
  for (const t of teacherDefs) {
    for (const cid of allClassIds) {
      await db.teacherClassSubject.create({
        data: { teacher_id: teacherId[t.name], class_id: cid, subject_id: subjectId[t.subject] },
      });
    }
  }
  for (const t of teacherDefs) {
    if (t.incharge) {
      await db.class.update({ where: { id: classId[t.incharge] }, data: { incharge_teacher_id: teacherId[t.name] } });
    }
  }

  console.log('Creating parent accounts...');
  let primaryParentId = '';
  for (const s of studentDefs) {
    const parentId = await createAccount({
      schoolId, role: 'parent', name: s.fatherName, phone: s.fatherPhone, designation: 'Parent', passwordHash,
    });
    await db.studentGuardian.create({
      data: { student_id: studentByName[s.name].id, guardian_id: parentId, relationship: 'father', is_primary: true },
    });
    if (s.name === 'Alan Vishal E') primaryParentId = parentId;
  }

  console.log('Seeding banners, news/events, calendar...');
  await db.banner.createMany({
    data: [
      { school_id: schoolId, title: 'Annual Day', description: "You grow up so fast in high school. It's not something you wait for, it just kind of happens. One day you'll look back and smile.", gradient_start_hex: '#6B4C3A', gradient_end_hex: '#3D2B22', sort_order: 0 },
      { school_id: schoolId, title: 'Sports Day', description: "Hard work beats talent when talent doesn't work hard. Run when you can, walk if you have to, crawl if you must — just never give up.", gradient_start_hex: '#1F7A6C', gradient_end_hex: '#12463D', sort_order: 1 },
      { school_id: schoolId, title: 'Science Exhibition', description: 'Our young scientists showcased 40+ working models this year, from hydraulic lifts to solar chargers.', gradient_start_hex: '#2C5DA8', gradient_end_hex: '#16305A', sort_order: 2 },
    ],
  });

  await db.newsEvent.createMany({
    data: [
      { school_id: schoolId, title: 'Annual Sports Day 2026', event_date: new Date('2026-08-20'), category: 'event', description: 'Join us for a full day of athletics, relay races and prize distribution at the main ground.', created_by: adminId },
      { school_id: schoolId, title: 'Independence Day Celebration', event_date: new Date('2026-08-15'), category: 'event', description: 'Flag hoisting at 8 AM followed by cultural performances by students.', created_by: adminId },
      { school_id: schoolId, title: 'New Uniform Vendor Announced', event_date: new Date('2026-08-05'), category: 'news', description: 'Uniforms are now available at the school store from Monday to Friday, 9 AM - 4 PM.', created_by: adminId },
      { school_id: schoolId, title: 'Science Exhibition Results', event_date: new Date('2026-07-28'), category: 'news', description: 'Congratulations to Class IX - B for winning the Best Innovation award.', created_by: adminId },
    ],
  });

  await db.calendarEvent.createMany({
    data: [
      { school_id: schoolId, event_date: new Date('2026-08-15'), title: 'Independence Day', type: 'holiday', created_by: adminId },
      { school_id: schoolId, event_date: new Date('2026-08-20'), title: 'Annual Sports Day', type: 'event', created_by: adminId },
      { school_id: schoolId, event_date: new Date('2026-08-25'), title: 'Unit Test - Term 2', type: 'exam', created_by: adminId },
      { school_id: schoolId, event_date: new Date('2026-08-29'), title: 'PTA Meeting', type: 'event', created_by: adminId },
    ],
  });

  console.log('Seeding notifications...');
  await db.notification.createMany({
    data: [
      { school_id: schoolId, title: 'Fee Reminder', message: 'Term 2 fees are due on 15th August. Please pay at the earliest.', audience_type: 'school', created_by: adminId },
      { school_id: schoolId, title: 'Holiday Notice', message: 'School will remain closed on 15th August for Independence Day.', audience_type: 'school', created_by: adminId },
      { school_id: schoolId, title: 'PTA Meeting', message: 'Parent-Teacher meeting scheduled for Class VIII on Saturday, 10 AM.', audience_type: 'class', audience_class_id: classId['VIII-A'], created_by: teacherId['Kavitha Ramesh'] },
      { school_id: schoolId, title: 'Homework Uploaded', message: 'New Mathematics homework has been uploaded for Class VIII - A.', audience_type: 'class', audience_class_id: classId['VIII-A'], created_by: teacherId['Kavitha Ramesh'] },
    ],
  });

  console.log('Seeding timetable...');
  type Slot = [string, string, string | null, string | null, string?];
  const timetableByClass: Record<string, Slot[]> = {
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
  for (const [klass, slots] of Object.entries(timetableByClass)) {
    let sortOrder = 0;
    for (const [start, end, subject, teacher, label] of slots) {
      await db.timetableSlot.create({
        data: {
          class_id: classId[klass],
          start_time: new Date(`1970-01-01T${start}:00Z`),
          end_time: new Date(`1970-01-01T${end}:00Z`),
          subject_id: subject ? subjectId[subject] : null,
          teacher_id: teacher ? teacherId[teacher] : null,
          label: label ?? null,
          sort_order: sortOrder++,
        },
      });
    }
  }

  console.log('Seeding homework...');
  const homeworkDefs = [
    { classKey: 'VIII-A', subject: 'Mathematics', teacher: 'Kavitha Ramesh', due_date: '2026-08-06', description: 'Complete exercise 5.2, questions 1 to 10 in the notebook.' },
    { classKey: 'VIII-A', subject: 'Science', teacher: 'Suresh Kumar', due_date: '2026-08-05', description: 'Prepare a short note on the water cycle with a labeled diagram.' },
    { classKey: 'VIII-A', subject: 'English', teacher: 'Priya Natarajan', due_date: '2026-08-04', description: 'Write an essay on "My Favourite Season" in about 150 words.' },
  ];
  const homeworkRows = [];
  for (const h of homeworkDefs) {
    const row = await db.homework.create({
      data: {
        class_id: classId[h.classKey],
        subject_id: subjectId[h.subject],
        assigned_by: teacherId[h.teacher],
        due_date: new Date(h.due_date),
        description: h.description,
      },
    });
    homeworkRows.push(row);
  }
  // The fan_out_homework_completions trigger already created one row per
  // VIII-A student for each homework above — mark Science + English done
  // for the primary demo student.
  for (const hw of homeworkRows.slice(1)) {
    await db.homeworkCompletion.update({
      where: { homework_id_student_id: { homework_id: hw.id, student_id: primaryStudent.id } },
      data: { is_completed: true, completed_at: new Date() },
    });
  }

  console.log('Seeding exam + marks...');
  const exam = await db.exam.create({
    data: { school_id: schoolId, class_id: classId['VIII-A'], name: 'Term 1 Exam', term: 'Term 1', academic_year: academicYear, exam_date: new Date('2026-06-10') },
  });
  await db.mark.createMany({
    data: [
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Mathematics'], marks_obtained: 92, total_marks: 100, grade: 'A+', entered_by: teacherId['Kavitha Ramesh'] },
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Science'], marks_obtained: 85, total_marks: 100, grade: 'A', entered_by: teacherId['Suresh Kumar'] },
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['English'], marks_obtained: 78, total_marks: 100, grade: 'B+', entered_by: teacherId['Priya Natarajan'] },
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Social Science'], marks_obtained: 88, total_marks: 100, grade: 'A', entered_by: teacherId['Karthik Subramani'] },
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Tamil'], marks_obtained: 91, total_marks: 100, grade: 'A+', entered_by: teacherId['Latha Devi'] },
      { exam_id: exam.id, student_id: primaryStudent.id, subject_id: subjectId['Computer Science'], marks_obtained: 95, total_marks: 100, grade: 'A+', entered_by: teacherId['Arun Kumar'] },
    ],
  });

  console.log('Seeding fees...');
  const feeStructureDefs = [
    { term: 'Term 1', due_date: '2026-06-15' },
    { term: 'Term 2', due_date: '2026-08-15' },
  ];
  const invoices = [];
  for (const fs of feeStructureDefs) {
    const structure = await db.feeStructure.create({
      data: { school_id: schoolId, class_id: classId['VIII-A'], term: fs.term, academic_year: academicYear, total_amount: 31500, due_date: new Date(fs.due_date) },
    });
    const invoice = await db.feeInvoice.create({
      data: { student_id: primaryStudent.id, fee_structure_id: structure.id, total_amount: structure.total_amount, due_date: structure.due_date },
    });
    invoices.push({ ...invoice, dueDateStr: fs.due_date });
  }
  const term1Invoice = invoices.find((i) => i.dueDateStr === '2026-06-15')!;
  await db.feePayment.create({
    data: { invoice_id: term1Invoice.id, amount: 31500, method: 'seed', transaction_ref: 'SEED-TERM1', recorded_by: adminId },
  });

  console.log('Seeding transport...');
  const route = await db.transportRoute.create({
    data: { school_id: schoolId, route_no: 'Route 07', vehicle_no: 'TN 45 AX 3321', driver_name: 'Mr. Ravindran', driver_phone: '9876501234' },
  });
  for (const s of Object.values(studentByName)) {
    if (s.class_id !== classId['VIII-A']) continue;
    await db.studentTransport.create({
      data: { student_id: s.id, route_id: route.id, pickup_point: 'Thillainagar Junction', pickup_time: new Date('1970-01-01T07:20:00Z') },
    });
  }

  console.log('Seeding online tests...');
  const testDefs = [
    { title: 'Mathematics Unit Test 1', subject: 'Mathematics', teacher: 'Kavitha Ramesh', test_date: '2026-07-20', duration: 30, total: 20 },
    { title: 'Science Quiz - Chapter 4', subject: 'Science', teacher: 'Suresh Kumar', test_date: '2026-08-10', duration: 20, total: 15 },
    { title: 'English Grammar Test', subject: 'English', teacher: 'Priya Natarajan', test_date: '2026-08-14', duration: 25, total: 25 },
  ];
  let mathsTestId = '';
  for (const t of testDefs) {
    const row = await db.onlineTest.create({
      data: {
        class_id: classId['VIII-A'], subject_id: subjectId[t.subject], title: t.title,
        test_date: new Date(t.test_date), duration_minutes: t.duration, total_marks: t.total,
        created_by: teacherId[t.teacher],
      },
    });
    if (t.title === 'Mathematics Unit Test 1') mathsTestId = row.id;
  }
  await db.onlineTestScore.create({
    data: { test_id: mathsTestId, student_id: primaryStudent.id, score_obtained: 18, submitted_at: new Date() },
  });

  console.log('Seeding remarks...');
  await db.remark.createMany({
    data: [
      { student_id: primaryStudent.id, teacher_id: teacherId['Kavitha Ramesh'], remark: 'Shows excellent leadership during group activities.', type: 'positive', remark_date: new Date('2026-08-01') },
      { student_id: studentByName['Irfhan A'].id, teacher_id: teacherId['Kavitha Ramesh'], remark: 'Needs to focus more during Mathematics class.', type: 'needs_improvement', remark_date: new Date('2026-07-28') },
    ],
  });

  console.log('Seeding leave requests...');
  const leaveDefs = [
    { from: '2026-08-10', to: '2026-08-11', reason: 'Family function' },
    { from: '2026-07-02', to: '2026-07-02', reason: 'Fever' },
  ];
  for (const l of leaveDefs) {
    const row = await db.leaveRequest.create({
      data: { student_id: primaryStudent.id, requested_by: primaryParentId, from_date: new Date(l.from), to_date: new Date(l.to), reason: l.reason },
    });
    await db.leaveRequest.update({
      where: { id: row.id },
      data: { status: 'approved', reviewed_by: teacherId['Kavitha Ramesh'], reviewed_at: new Date() },
    });
  }

  console.log('Seeding chat...');
  const thread1 = await db.chatThread.create({ data: { school_id: schoolId } });
  await db.chatParticipant.createMany({
    data: [
      { thread_id: thread1.id, profile_id: primaryParentId },
      { thread_id: thread1.id, profile_id: teacherId['Kavitha Ramesh'] },
    ],
  });
  await db.chatMessage.createMany({
    data: [
      { thread_id: thread1.id, sender_id: teacherId['Kavitha Ramesh'], body: 'Good morning! Alan did great in the quiz today.' },
      { thread_id: thread1.id, sender_id: primaryParentId, body: 'That is wonderful to hear, thank you!' },
    ],
  });
  const thread2 = await db.chatThread.create({ data: { school_id: schoolId } });
  await db.chatParticipant.createMany({
    data: [
      { thread_id: thread2.id, profile_id: primaryParentId },
      { thread_id: thread2.id, profile_id: adminId },
    ],
  });
  await db.chatMessage.create({
    data: { thread_id: thread2.id, sender_id: adminId, body: 'Your fee payment has been received. Thank you.' },
  });

  console.log("Seeding today's attendance for VIII-A...");
  for (const s of Object.values(studentByName)) {
    if (s.class_id !== classId['VIII-A']) continue;
    await db.attendanceRecord.create({
      data: { student_id: s.id, class_id: classId['VIII-A'], status: 'present', marked_by: teacherId['Kavitha Ramesh'] },
    });
  }

  console.log('\nDone. Every seeded account uses the password: ' + DEMO_PASSWORD);
  console.log('School slug to log in with: ' + SCHOOL_SLUG);
  console.log("Try admin phone 9000000001, teacher phone 9000000002 (Kavitha Ramesh), or parent phone 9000000003 (Alan Vishal's father).");
  console.log('Super Admin phone 9000000009 logs in from any school build (schoolSlug is ignored for platform admins).');
}

main()
  .catch((err) => {
    console.error('\nSeed failed:', err);
    process.exit(1);
  })
  .finally(async () => {
    await db.$disconnect();
  });
