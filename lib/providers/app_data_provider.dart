import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/repositories/academics_repository.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/content_repository.dart';
import '../data/repositories/fees_repository.dart';
import '../data/repositories/leave_repository.dart';
import '../data/repositories/notifications_repository.dart';
import '../data/repositories/roster_repository.dart';
import '../data/repositories/substitute_repository.dart';
import '../data/repositories/transport_repository.dart';
import '../models/app_models.dart';

/// Single provider fronting all real domain data for the app. Every screen
/// keeps calling the same method names it always has — internally, each
/// method now awaits a Supabase-backed repository call instead of mutating
/// an in-memory mock list. Call [initialize] once after login (or session
/// restore) before any screen reads from this provider.
class AppDataProvider extends ChangeNotifier {
  static const _academicYear = '2026-27';

  final _roster = RosterRepository();
  final _content = ContentRepository();
  final _notificationsRepo = NotificationsRepository();
  final _leaveRepo = LeaveRepository();
  final _chatRepo = ChatRepository();
  final _feesRepo = FeesRepository();
  final _transportRepo = TransportRepository();
  final _academics = AcademicsRepository();
  final _substituteRepo = SubstituteRepository();

  bool isLoading = true;
  String _schoolId = '';
  String _myProfileId = '';
  UserRole _myRole = UserRole.parent;

  List<ClassRow> _classes = [];
  Map<String, ClassRow> _classesById = {};
  Map<String, String> _classIdBySection = {};
  Map<String, String> _classSectionByClassId = {};
  Map<String, String> _subjectNamesById = {};
  ClassRow? _myInchargeClass;
  SubstituteAssignment? _myTodaySubstituteAssignment;

  List<StudentModel> students = [];
  List<TeacherModel> teachers = [];
  List<BannerItem> banners = [];
  List<NotificationItem> notifications = [];
  List<LeaveRequest> leaveRequests = [];
  List<NewsEvent> newsEvents = [];
  List<ChatThread> chatThreads = [];
  List<HomeworkItem> homework = [];
  List<MarksItem> marks = [];
  List<FeeDetail> fees = [];
  TransportInfo? transportInfo;
  List<CalendarEventItem> calendarEvents = [];
  List<OnlineTestItem> onlineTests = [];
  List<RemarkItem> remarks = [];
  List<AttendanceRecord> todayAttendance = [];
  List<TeacherAbsence> teacherAbsences = [];
  List<SubstituteAssignment> mySubstituteAssignments = [];

  final Map<String, List<TimetableSlot>> _timetables = {};

  StudentModel get primaryStudent => students.first;

  List<TimetableSlot> timetableFor(String classSection) =>
      _timetables[classSection] ?? const [];

  int get unreadNotificationCount =>
      notifications.where((n) => !n.isRead).length;

  /// Distinct "Class - Section" combinations, in first-seen order. Includes
  /// every classroom on record — not just ones with students already
  /// enrolled — so a freshly-added empty classroom can still be allotted to
  /// a staff member as class incharge.
  List<String> get classSections {
    final seen = <String>{};
    for (final c in _classes) {
      seen.add(c.classSection);
    }
    for (final s in students) {
      seen.add('${s.className} - ${s.section}');
    }
    return seen.toList();
  }

  /// The underlying classroom rows, for screens that need to edit a
  /// classroom's own name/section rather than just its "Class - Section" key.
  List<ClassRow> get classrooms => List.unmodifiable(_classes);

  /// Every classroom the current teacher is the class-incharge of — unlike
  /// [_myInchargeClass] (which several other flows key off and only ever
  /// keeps the last match), this supports a teacher having more than one
  /// incharge class, for the attendance PDF report's class picker.
  List<ClassRow> get myInchargeClassrooms =>
      _classes.where((c) => c.inchargeTeacherId == _myProfileId).toList();

  List<StudentModel> studentsIn(String classSection) => students
      .where((s) => '${s.className} - ${s.section}' == classSection)
      .toList();

  TeacherModel? inchargeOf(String classSection) {
    for (final t in teachers) {
      if (t.classIncharge == classSection) return t;
    }
    return null;
  }

  /// Today's ACTIVE substitute assignment for the signed-in teacher, if any
  /// — null when they're a class incharge (their own class always takes
  /// priority for the single [todayAttendance] slot this app models; a
  /// teacher who is simultaneously incharge of one class AND a substitute
  /// for another on the same day is a known, accepted edge case this single
  /// "today's attendance" list doesn't cover), or simply not a substitute
  /// today. Drives the dashboard badge and the substitute-attendance banner.
  SubstituteAssignment? get todaySubstituteAssignment =>
      _myInchargeClass == null ? _myTodaySubstituteAssignment : null;

  int get pendingSubstituteDutyCount => mySubstituteAssignments.length;

  int get pendingAbsenceReviewCount =>
      teacherAbsences.where((a) => a.status == LeaveStatus.pending).length;

  /// Matches the backend's `today()` helper (attendance.ts et al.), which is
  /// UTC-based rather than school-timezone-aware — reusing that exact
  /// existing convention here (rather than local device time) keeps this
  /// date-scoped substitute-assignment matching consistent with whatever
  /// "today" the backend resolves for the same GET/PUT /attendance calls.
  static String todayIso() => DateTime.now().toUtc().toIso8601String().substring(0, 10);

  /// Loads everything the current signed-in user is allowed to see. Row
  /// Level Security does the actual scoping server-side — a parent's
  /// `students` naturally comes back as just their own child(ren), a
  /// teacher's as just their own classes, admin sees the whole school.
  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();

    final profile = await _roster.fetchMyProfile();
    _schoolId = profile['school_id'] as String;
    _myProfileId = profile['id'] as String;
    _myRole = UserRole.values.byName(profile['role'] as String);

    await _loadAll();

    isLoading = false;
    notifyListeners();
  }

  /// Re-fetches everything [initialize] does, without touching [isLoading] —
  /// used for pull-to-refresh, which must never trigger the full-screen
  /// loading state. Row Level Security/backend authorization does the actual
  /// scoping, same as on first load, so a refresh can never surface data the
  /// signed-in user isn't allowed to see.
  Future<void> refresh() async {
    await _loadAll();
    notifyListeners();
  }

  Future<void> _loadAll() async {
    await _refreshClassAndSubjectCaches();

    students = await _roster.fetchStudents(_classesById);
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);

    _myInchargeClass = null;
    for (final c in _classes) {
      if (c.inchargeTeacherId == _myProfileId) _myInchargeClass = c;
    }

    banners = await _content.fetchBanners();
    newsEvents = await _content.fetchNewsEvents();
    calendarEvents = await _content.fetchCalendarEvents();
    notifications = await _notificationsRepo.fetchNotifications(_myProfileId);
    leaveRequests = await _leaveRepo.fetchLeaveRequests({
      for (final s in students) s.id: s.name,
    });
    remarks = await _academics.fetchRemarks({
      for (final s in students) s.id: s.name,
    });
    chatThreads = await _chatRepo.fetchThreads(_myProfileId);

    homework = await _academics.fetchHomework(
      subjectNamesById: _subjectNamesById,
      classSectionByClassId: _classSectionByClassId,
      forStudentId: _myRole == UserRole.parent ? primaryStudent.id : null,
    );

    for (final section in classSections) {
      final classId = _classIdBySection[section];
      if (classId == null) continue;
      _timetables[section] = await _academics.fetchTimetable(
        classId,
        subjectNamesById: _subjectNamesById,
        teacherNamesById: {for (final t in teachers) t.id: t.name},
      );
    }

    if (students.isNotEmpty) {
      marks = await _academics.fetchMarks(primaryStudent.id, _subjectNamesById);
      if (_myRole != UserRole.teacher) {
        fees = await _feesRepo.fetchFees(primaryStudent.id);
      }
      if (_myRole == UserRole.parent) {
        transportInfo = await _transportRepo.fetchTransportFor(
          primaryStudent.id,
        );
      }
      final myClassSection =
          '${primaryStudent.className} - ${primaryStudent.section}';
      final onlineTestClassId =
          _myInchargeClass?.id ?? _classIdBySection[myClassSection];
      if (onlineTestClassId != null) {
        onlineTests = await _academics.fetchOnlineTests(
          onlineTestClassId,
          subjectNamesById: _subjectNamesById,
          forStudentId: _myRole == UserRole.parent ? primaryStudent.id : null,
        );
      }
    }

    mySubstituteAssignments = _myRole == UserRole.teacher
        ? await _substituteRepo.fetchMyAssignments()
        : [];
    teacherAbsences = await _substituteRepo.fetchTeacherAbsences(
      teacherId: _myRole == UserRole.teacher ? _myProfileId : null,
      teacherNamesById: {for (final t in teachers) t.id: t.name},
    );
    final todayIso = AppDataProvider.todayIso();
    _myTodaySubstituteAssignment = null;
    for (final a in mySubstituteAssignments) {
      if (a.assignmentDate == todayIso && a.status == SubstituteStatus.active) {
        _myTodaySubstituteAssignment = a;
        break;
      }
    }

    // Class-incharge takes priority (matches today's behavior exactly); a
    // non-incharge teacher who holds an active substitute assignment for
    // today gets that class's roster here instead — the only change to this
    // existing attendance-loading flow.
    final attendanceClassId = _myInchargeClass?.id ?? _myTodaySubstituteAssignment?.classId;
    if (attendanceClassId != null) {
      final section = _myInchargeClass?.classSection ?? _myTodaySubstituteAssignment?.classSection;
      final classStudents = section != null ? studentsIn(section) : const <StudentModel>[];
      todayAttendance = await _academics.fetchTodayAttendance(classStudents, attendanceClassId);
    }
  }

  Future<void> _refreshClassAndSubjectCaches() async {
    _classes = await _roster.fetchClasses();
    _classesById = {for (final c in _classes) c.id: c};
    _classIdBySection = {for (final c in _classes) c.classSection: c.id};
    _classSectionByClassId = {for (final c in _classes) c.id: c.classSection};
    _subjectNamesById = await _roster.fetchSubjectNamesById();
  }

  /// Clears all in-memory state on logout so the next login starts fresh.
  void reset() {
    isLoading = true;
    students = [];
    teachers = [];
    banners = [];
    notifications = [];
    leaveRequests = [];
    newsEvents = [];
    chatThreads = [];
    homework = [];
    marks = [];
    fees = [];
    transportInfo = null;
    calendarEvents = [];
    onlineTests = [];
    remarks = [];
    todayAttendance = [];
    teacherAbsences = [];
    mySubstituteAssignments = [];
    _timetables.clear();
    _classes = [];
    _classesById = {};
    _classIdBySection = {};
    _classSectionByClassId = {};
    _subjectNamesById = {};
    _myInchargeClass = null;
    _myTodaySubstituteAssignment = null;
  }

  Future<void> markNotificationRead(NotificationItem item) async {
    if (item.isRead) return;
    item.isRead = true;
    notifyListeners();
    await _notificationsRepo.markRead(item.id);
  }

  Future<void> toggleHomeworkComplete(HomeworkItem item) async {
    final newValue = !item.isCompleted;
    item.isCompleted = newValue;
    notifyListeners();
    await _academics.setHomeworkCompletion(
      item.id!,
      primaryStudent.id,
      newValue,
    );
  }

  Future<void> addHomework(HomeworkItem item) async {
    final classRow = await _roster.resolveOrCreateClass(
      item.className,
      schoolId: _schoolId,
      academicYear: _academicYear,
    );
    final subjectId = await _roster.resolveOrCreateSubject(
      item.subject,
      schoolId: _schoolId,
    );
    await _refreshClassAndSubjectCaches();
    final created = await _academics.addHomework(
      item,
      classId: classRow.id,
      subjectId: subjectId,
      assignedBy: _myProfileId,
    );
    homework.insert(0, created);
    notifyListeners();
  }

  Future<void> submitLeaveRequest(LeaveRequest request) async {
    final created = await _leaveRepo.submitLeaveRequest(
      request,
      requestedBy: _myProfileId,
    );
    leaveRequests.insert(0, created);
    notifyListeners();
  }

  Future<void> updateLeaveStatus(
    LeaveRequest request,
    LeaveStatus status,
  ) async {
    await _leaveRepo.reviewLeaveRequest(request.id!, status);
    request.status = status;
    notifyListeners();
  }

  /// [teacherId] is only honored by the backend when the caller is an admin
  /// (creates an auto-approved absence for that teacher, immediately
  /// triggering automatic substitute search); a teacher caller always
  /// raises their own pending self-request regardless of [teacherId].
  Future<TeacherAbsence> submitTeacherAbsence({
    String? teacherId,
    required String teacherName,
    required String fromDate,
    required String toDate,
    required String reason,
  }) async {
    final created = await _substituteRepo.submitTeacherAbsence(
      teacherId: teacherId,
      teacherName: teacherName,
      fromDate: fromDate,
      toDate: toDate,
      reason: reason,
    );
    teacherAbsences.insert(0, created);
    notifyListeners();
    return created;
  }

  /// Approving fans out into automatic substitute assignments server-side;
  /// this provider only reflects the absence's own status locally — view the
  /// coverage screen (fetchSubstituteCoverage) to see resulting assignments.
  Future<void> reviewTeacherAbsence(TeacherAbsence absence, LeaveStatus status) async {
    await _substituteRepo.reviewTeacherAbsence(absence.id!, status);
    absence.status = status;
    notifyListeners();
  }

  /// Admin coverage view for one date (defaults to today) — fetched on
  /// demand rather than cached on this provider, since it's date-scoped.
  Future<List<SubstituteAssignment>> fetchSubstituteCoverage({String? date}) {
    return _substituteRepo.fetchCoverage(date: date);
  }

  Future<SubstituteAssignment> reassignSubstitute(String assignmentId, String? substituteTeacherId) {
    return _substituteRepo.reassignSubstitute(assignmentId, substituteTeacherId);
  }

  Future<SubstituteAssignment> cancelSubstituteAssignment(String assignmentId) {
    return _substituteRepo.cancelAssignment(assignmentId);
  }

  Future<void> sendChatMessage(ChatThread thread, String text) async {
    final message = await _chatRepo.sendMessage(thread.id, _myProfileId, text);
    thread.messages.add(message);
    notifyListeners();
  }

  Future<void> payFee(FeeDetail fee) async {
    final amount = fee.pendingAmount;
    await _feesRepo.payFee(fee.id, amount);
    fee.paidAmount = fee.totalAmount;
    notifyListeners();
  }

  Future<void> setAttendance(
    AttendanceRecord record,
    AttendanceStatus status,
  ) async {
    record.status = status;
    notifyListeners();
    final classId = _myInchargeClass?.id ?? _myTodaySubstituteAssignment?.classId;
    if (classId == null) return;
    await _academics.setAttendance(
      record.student.id,
      classId,
      status,
      _myProfileId,
    );
  }

  void submitAttendance() {
    notifyListeners();
  }

  /// Downloads the class-incharge attendance PDF report. The backend
  /// independently re-checks that the caller is the incharge teacher of
  /// [classId] — see AcademicsRepository.downloadAttendanceReport.
  Future<Uint8List> downloadAttendanceReport({
    required String classId,
    required DateTime from,
    required DateTime to,
    required String mode,
  }) {
    return _academics.downloadAttendanceReport(
      classId: classId,
      from: from,
      to: to,
      mode: mode,
    );
  }

  Future<void> submitOnlineTestScore(OnlineTestItem test, int score) async {
    await _academics.submitOnlineTestScore(test.id, primaryStudent.id, score);
    final index = onlineTests.indexWhere((t) => t.id == test.id);
    if (index == -1) return;
    onlineTests[index] = OnlineTestItem(
      id: test.id,
      title: test.title,
      subject: test.subject,
      date: test.date,
      durationMinutes: test.durationMinutes,
      totalMarks: test.totalMarks,
      scoreObtained: score,
    );
    notifyListeners();
  }

  Future<void> addRemark(RemarkItem remark) async {
    final created = await _academics.addRemark(remark, teacherId: _myProfileId);
    remarks.insert(0, created);
    notifyListeners();
  }

  /// Creates a real login account for the new teacher; returns the temporary
  /// password to show the admin so they can hand it to the teacher.
  Future<String> addTeacher(TeacherModel teacher) async {
    final subjectId = await _roster.resolveOrCreateSubject(
      teacher.subject,
      schoolId: _schoolId,
    );
    final classIds = <String>[];
    if (teacher.classIncharge != null) {
      final classRow = await _roster.resolveOrCreateClass(
        teacher.classIncharge!,
        schoolId: _schoolId,
        academicYear: _academicYear,
      );
      classIds.add(classRow.id);
    }
    final result = await _roster.provisionTeacher(
      teacher,
      subjectId: subjectId,
      classIds: classIds,
    );
    if (teacher.classIncharge != null) {
      await _applyClassIncharge(result.teacher.id, teacher.classIncharge);
    }
    await _refreshClassAndSubjectCaches();
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);
    notifyListeners();
    return result.temporaryPassword;
  }

  /// Creates a real login account for [student]'s parent; returns the
  /// temporary password to show whoever created it (their own incharge
  /// teacher, or an admin) so it can be handed to the parent.
  Future<String> addParentAccount(
    StudentModel student, {
    required String name,
    required String phone,
  }) {
    return _roster.provisionParent(
      studentId: student.id,
      name: name,
      phone: phone,
    );
  }

  Future<void> saveTeacherEdits(TeacherModel teacher) async {
    final subjectId = await _roster.resolveOrCreateSubject(
      teacher.subject,
      schoolId: _schoolId,
    );
    await _roster.updateTeacher(teacher, subjectId: subjectId);
    await _applyClassIncharge(teacher.id, teacher.classIncharge);
    await _refreshClassAndSubjectCaches();
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);
    notifyListeners();
  }

  Future<void> deleteTeacher(TeacherModel teacher) async {
    await _roster.deactivateTeacher(teacher.id);
    teachers.removeWhere((t) => t.id == teacher.id);
    notifyListeners();
  }

  Future<void> assignClassIncharge(
    TeacherModel teacher,
    String? classSection,
  ) async {
    await _applyClassIncharge(teacher.id, classSection);
    await _refreshClassAndSubjectCaches();
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);
    notifyListeners();
  }

  /// A class has one incharge, and (by this app's convention) a teacher is
  /// incharge of at most one class — clears whichever end previously held
  /// the relationship before assigning the new one.
  Future<void> _applyClassIncharge(
    String teacherId,
    String? classSection,
  ) async {
    for (final c in _classes) {
      if (c.inchargeTeacherId == teacherId && c.classSection != classSection) {
        await _roster.setClassIncharge(c.id, null);
      }
    }
    if (classSection == null) return;
    final classRow = await _roster.resolveOrCreateClass(
      classSection,
      schoolId: _schoolId,
      academicYear: _academicYear,
    );
    await _roster.setClassIncharge(classRow.id, teacherId);
  }

  /// Adds a brand-new classroom (e.g. "Class 6 - C") so it becomes available
  /// immediately for staff allotment, even before any student is enrolled.
  Future<void> addClassroom(String name, String section) async {
    await _roster.createClass(
      schoolId: _schoolId,
      name: name,
      section: section,
      academicYear: _academicYear,
    );
    await _refreshClassAndSubjectCaches();
    notifyListeners();
  }

  Future<void> updateClassroom(
    ClassRow classroom,
    String name,
    String section,
  ) async {
    await _roster.updateClassDetails(
      classroom.id,
      name: name,
      section: section,
    );
    await _refreshClassAndSubjectCaches();
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);
    notifyListeners();
  }

  Future<void> deleteClassroom(ClassRow classroom) async {
    await _roster.deactivateClass(classroom.id);
    await _refreshClassAndSubjectCaches();
    teachers = await _roster.fetchTeachers(_subjectNamesById, _classes);
    notifyListeners();
  }

  /// Adds a new home-page poster (e.g. a fresh "Annual Day" or event
  /// announcement) so it appears immediately in the dashboard carousel.
  Future<void> addBanner({
    required String title,
    required String description,
    required String gradientStartHex,
    required String gradientEndHex,
    int sortOrder = 0,
  }) async {
    await _content.createBanner(
      title: title,
      description: description,
      gradientStartHex: gradientStartHex,
      gradientEndHex: gradientEndHex,
      sortOrder: sortOrder,
    );
    banners = await _content.fetchBanners();
    notifyListeners();
  }

  Future<void> updateBanner(
    BannerItem existing, {
    required String title,
    required String description,
    required String gradientStartHex,
    required String gradientEndHex,
  }) async {
    await _content.updateBanner(
      existing.id,
      title: title,
      description: description,
      gradientStartHex: gradientStartHex,
      gradientEndHex: gradientEndHex,
    );
    banners = await _content.fetchBanners();
    notifyListeners();
  }

  Future<void> deleteBanner(BannerItem existing) async {
    await _content.deactivateBanner(existing.id);
    banners = await _content.fetchBanners();
    notifyListeners();
  }

  Future<void> addStudent(StudentModel student) async {
    final classSection = '${student.className} - ${student.section}';
    final classRow = await _roster.resolveOrCreateClass(
      classSection,
      schoolId: _schoolId,
      academicYear: _academicYear,
    );
    await _refreshClassAndSubjectCaches();
    final created = await _roster.addStudent(
      student,
      _classesById,
      schoolId: _schoolId,
      classId: classRow.id,
    );
    students.add(created);
    notifyListeners();
  }

  Future<void> saveStudentEdits(StudentModel student) async {
    await _roster.updateStudent(student);
    notifyListeners();
  }

  Future<void> deleteStudent(StudentModel student) async {
    await _roster.deleteStudent(student.id);
    students.removeWhere((s) => s.id == student.id);
    notifyListeners();
  }

  Future<void> addTimetableSlot(String classSection, TimetableSlot slot) async {
    final classRow = await _roster.resolveOrCreateClass(
      classSection,
      schoolId: _schoolId,
      academicYear: _academicYear,
    );
    final isBreak = slot.teacher == '-';
    final subjectId = isBreak
        ? null
        : await _roster.resolveOrCreateSubject(
            slot.subject,
            schoolId: _schoolId,
          );
    final teacherId = isBreak ? null : _teacherIdByName(slot.teacher);
    await _refreshClassAndSubjectCaches();
    final sortOrder = (_timetables[classSection]?.length ?? 0);
    final created = await _academics.addTimetableSlot(
      classRow.id,
      slot,
      subjectId: subjectId,
      teacherId: teacherId,
      sortOrder: sortOrder,
    );
    _timetables.putIfAbsent(classSection, () => []).add(created);
    notifyListeners();
  }

  Future<void> saveTimetableSlotEdits(
    String classSection,
    TimetableSlot slot,
  ) async {
    final isBreak = slot.teacher == '-';
    final subjectId = isBreak
        ? null
        : await _roster.resolveOrCreateSubject(
            slot.subject,
            schoolId: _schoolId,
          );
    final teacherId = isBreak ? null : _teacherIdByName(slot.teacher);
    await _academics.updateTimetableSlot(
      slot.id!,
      slot,
      subjectId: subjectId,
      teacherId: teacherId,
    );
    notifyListeners();
  }

  Future<void> deleteTimetableSlot(
    String classSection,
    TimetableSlot slot,
  ) async {
    await _academics.deleteTimetableSlot(slot.id!);
    _timetables[classSection]?.removeWhere((s) => s.id == slot.id);
    notifyListeners();
  }

  String? _teacherIdByName(String name) {
    for (final t in teachers) {
      if (t.name == name) return t.id;
    }
    return null;
  }
}
