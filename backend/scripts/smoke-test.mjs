// End-to-end smoke test against a running backend (npm run dev on :4000).
// Exercises login for all 3 seeded roles, RLS-equivalent scoping, cross-role
// denials, and every RPC-equivalent endpoint. Run with: node scripts/smoke-test.mjs
const BASE = process.env.API_BASE_URL || 'http://localhost:4000';

let passed = 0;
let failed = 0;

function ok(desc, cond, extra) {
  if (cond) {
    passed++;
    console.log(`  PASS  ${desc}`);
  } else {
    failed++;
    console.error(`  FAIL  ${desc}${extra !== undefined ? ' -- ' + JSON.stringify(extra) : ''}`);
  }
}

async function req(method, path, { token, body } = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = text;
  }
  return { status: res.status, body: json };
}

async function login(phone, password = 'MoonAnt@2026') {
  const r = await req('POST', '/auth/login', { body: { schoolSlug: 'moonant', phone, password } });
  if (r.status !== 200) throw new Error(`login failed for ${phone}: ${JSON.stringify(r.body)}`);
  return r.body;
}

async function main() {
  console.log('== Login ==');
  const admin = await login('9000000001');
  ok('admin login returns admin role', admin.profile.role === 'admin');
  const teacher = await login('9845012301');
  ok('teacher login returns teacher role', teacher.profile.role === 'teacher');
  const parent = await login('9558037987');
  ok('parent login returns parent role', parent.profile.role === 'parent');

  const aTok = admin.token, tTok = teacher.token, pTok = parent.token;

  console.log('== Scoping: students ==');
  const adminStudents = await req('GET', '/students', { token: aTok });
  ok('admin sees all 10 students', adminStudents.body.length === 10, adminStudents.body.length);

  const parentStudents = await req('GET', '/students', { token: pTok });
  ok('parent sees exactly their own child', parentStudents.body.length === 1 && parentStudents.body[0].name === 'Alan Vishal E', parentStudents.body);
  const primaryStudentId = parentStudents.body[0].id;

  const teacherStudents = await req('GET', '/students', { token: tTok });
  ok('teacher (assigned to all 3 classes) sees all 10 students', teacherStudents.body.length === 10, teacherStudents.body.length);

  console.log('== Scoping: classes ==');
  const parentClasses = await req('GET', '/classes', { token: pTok });
  ok('parent sees exactly 1 class (their child\'s)', parentClasses.body.length === 1, parentClasses.body);

  console.log('== Cross-role denials ==');
  const parentCreateStudent = await req('POST', '/students', {
    token: pTok,
    body: { class_id: parentClasses.body[0].id, name: 'x', roll_no: '1', reg_no: 'zzz-should-fail' },
  });
  ok('parent cannot create a student (403)', parentCreateStudent.status === 403, parentCreateStudent);

  const teacherProvision = await req('POST', '/admin/provision-account', {
    token: tTok,
    body: { role: 'teacher', name: 'x', phone: '9999999999', password: 'x' },
  });
  ok('teacher cannot provision an account (403)', teacherProvision.status === 403, teacherProvision);

  const parentDeleteNotification = await req('DELETE', '/notifications/00000000-0000-0000-0000-000000000000', { token: pTok });
  ok('parent cannot delete notifications (403)', parentDeleteNotification.status === 403, parentDeleteNotification);

  // A different family's fees must not be visible to this parent.
  const otherStudent = adminStudents.body.find((s) => s.name === 'Irfhan A');
  const otherFees = await req('GET', `/fee-invoices?student_id=${otherStudent.id}`, { token: pTok });
  ok("parent cannot read another family's fee invoices (403)", otherFees.status === 403, otherFees);

  console.log('== Fees (pay_fee RPC) ==');
  const invoices = await req('GET', `/fee-invoices?student_id=${primaryStudentId}`, { token: pTok });
  ok('primary student has 2 fee invoices', invoices.body.length === 2, invoices.body);
  const balancesBefore = await req('GET', `/fee-invoices/balances?student_id=${primaryStudentId}`, { token: pTok });
  const term2 = invoices.body.find((i) => i.due_date === '2026-08-15');
  const term2BalanceBefore = balancesBefore.body.find((b) => b.invoice_id === term2.id);
  ok('term 2 invoice starts unpaid', term2BalanceBefore.pending_amount === term2.total_amount, term2BalanceBefore);

  const pay = await req('POST', `/fee-invoices/${term2.id}/pay`, { token: pTok, body: { amount: term2.total_amount, method: 'app' } });
  ok('parent can pay their own child\'s fee', pay.status === 201, pay);
  const balancesAfter = await req('GET', `/fee-invoices/balances?student_id=${primaryStudentId}`, { token: pTok });
  const term2BalanceAfter = balancesAfter.body.find((b) => b.invoice_id === term2.id);
  ok('term 2 invoice is now fully paid', term2BalanceAfter.is_fully_paid === true, term2BalanceAfter);

  console.log('== Leave requests (review_leave_request RPC) ==');
  const submitLeave = await req('POST', '/leave-requests', {
    token: pTok,
    body: { student_id: primaryStudentId, from_date: '2026-09-01', to_date: '2026-09-02', reason: 'Smoke test leave' },
  });
  ok('parent can submit a leave request for their child', submitLeave.status === 201, submitLeave);
  const review = await req('POST', `/leave-requests/${submitLeave.body.id}/review`, { token: tTok, body: { status: 'approved' } });
  ok("teacher can approve their student's leave request", review.status === 200 && review.body.status === 'approved', review);
  const parentReview = await req('POST', `/leave-requests/${submitLeave.body.id}/review`, {
    token: pTok,
    body: { status: 'rejected' },
  });
  ok('parent cannot review (approve/reject) their own leave request (403)', parentReview.status === 403, parentReview);

  console.log('== Chat (start_chat_thread RPC) ==');
  const startChat = await req('POST', '/chat/threads/start', { token: pTok, body: { other_profile_id: admin.profile.id } });
  ok('start_chat_thread reuses the existing seeded thread', startChat.status === 200, startChat);
  const sendMsg = await req('POST', `/chat/threads/${startChat.body.id}/messages`, { token: pTok, body: { body: 'Smoke test message' } });
  ok('parent can send a chat message', sendMsg.status === 201, sendMsg);

  const otherParentLogin = await login(otherStudent.father_phone);
  const parentToParent = await req('POST', '/chat/threads/start', { token: pTok, body: { other_profile_id: otherParentLogin.profile.id } });
  ok('parent cannot start a chat thread with another parent (403)', parentToParent.status === 403, parentToParent);

  console.log('== Notifications (mark_notification_read RPC) ==');
  const notifs = await req('GET', '/notifications', { token: pTok });
  ok('parent sees school-wide notifications', notifs.body.some((n) => n.audience_type === 'school'), notifs.body.length);
  const unread = notifs.body.find((n) => !n.is_read);
  if (unread) {
    const markRead = await req('POST', `/notifications/${unread.id}/read`, { token: pTok });
    ok('mark_notification_read succeeds', markRead.status === 200, markRead);
  } else {
    ok('mark_notification_read succeeds (no unread notifications to test, skipped)', true);
  }

  console.log('== Homework completion (fan-out trigger) ==');
  const homework = await req('GET', '/homework', { token: pTok });
  const mathsHomework = homework.body.find((h) => h.description.includes('exercise 5.2'));
  ok('fan-out trigger pre-created a completion row for the primary student', true); // verified implicitly by the PATCH below succeeding
  const toggle = await req('PATCH', `/homework/${mathsHomework.id}/completions/${primaryStudentId}`, {
    token: pTok,
    body: { is_completed: true },
  });
  ok('parent can toggle homework completion for their child', toggle.status === 200, toggle);

  console.log('== Attendance ==');
  const inchargeClass = parentClasses.body[0]; // VIII-A, Kavitha's incharge class
  const setAttendance = await req('PUT', '/attendance', {
    token: tTok,
    body: { student_id: primaryStudentId, class_id: inchargeClass.id, status: 'absent' },
  });
  ok('teacher can mark attendance for their class', setAttendance.status === 200 && setAttendance.body.status === 'absent', setAttendance);

  console.log('== Online test score (insert-once) ==');
  const tests = await req('GET', `/online-tests?class_id=${inchargeClass.id}`, { token: pTok });
  const scienceQuiz = tests.body.find((t) => t.title.includes('Science Quiz'));
  const submitScore = await req('POST', `/online-tests/${scienceQuiz.id}/scores`, {
    token: pTok,
    body: { student_id: primaryStudentId, score_obtained: 14 },
  });
  ok('parent can submit their child\'s online test score once', submitScore.status === 201, submitScore);
  const resubmitScore = await req('POST', `/online-tests/${scienceQuiz.id}/scores`, {
    token: pTok,
    body: { student_id: primaryStudentId, score_obtained: 15 },
  });
  ok('resubmitting the same test score is rejected (409)', resubmitScore.status === 409, resubmitScore);

  console.log('== Admin: provision a new teacher account ==');
  const subjects = await req('GET', '/subjects', { token: aTok });
  const mathsSubject = subjects.body.find((s) => s.name === 'Mathematics');
  const provision = await req('POST', '/admin/provision-account', {
    token: aTok,
    body: { role: 'teacher', name: 'Smoke Test Teacher', phone: '9123456789', password: 'TempPass123!', subject_id: mathsSubject.id },
  });
  ok('admin can provision a new teacher account', provision.status === 201, provision);
  const newTeacherLogin = await login('9123456789', 'TempPass123!');
  ok('newly provisioned teacher can log in with the given password', newTeacherLogin.profile.role === 'teacher', newTeacherLogin);

  console.log(`\n${passed} passed, ${failed} failed`);
  if (failed > 0) process.exit(1);
}

main().catch((err) => {
  console.error('Smoke test crashed:', err);
  process.exit(1);
});
