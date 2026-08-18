import 'dart:typed_data';
import '../../core/api_client.dart';
import '../../models/app_models.dart';

/// Homework, timetable, marks/exams, online tests, remarks and attendance —
/// grouped together since they all key off the same class/subject/teacher
/// lookups already cached by AppDataProvider and passed in as plain maps.
class AcademicsRepository {
  String _shortTime(String sqlTime) => sqlTime.length >= 5 ? sqlTime.substring(0, 5) : sqlTime;

  (String start, String end) _parseTimeRange(String text) {
    final match = RegExp(r'^\s*(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})\s*$').firstMatch(text);
    if (match == null) {
      throw const FormatException('Time must look like "09:00 - 09:45".');
    }
    return (match.group(1)!, match.group(2)!);
  }

  // ---------------------------------------------------------------- homework

  Future<List<HomeworkItem>> fetchHomework({
    required Map<String, String> subjectNamesById,
    required Map<String, String> classSectionByClassId,
    String? forStudentId,
  }) async {
    final rows = (await ApiClient.get('/homework')) as List;
    var completedByHomeworkId = const <String, bool>{};
    if (forStudentId != null) {
      final completions = (await ApiClient.get('/homework/completions', query: {'student_id': forStudentId})) as List;
      completedByHomeworkId = {for (final c in completions) c['homework_id'] as String: c['is_completed'] as bool};
    }
    return rows
        .map((r) => HomeworkItem(
              id: r['id'] as String,
              subject: subjectNamesById[r['subject_id']] ?? '',
              className: classSectionByClassId[r['class_id']] ?? '',
              date: r['due_date'] as String,
              description: r['description'] as String,
              isCompleted: completedByHomeworkId[r['id']] ?? false,
            ))
        .toList();
  }

  Future<HomeworkItem> addHomework(
    HomeworkItem item, {
    required String classId,
    required String subjectId,
    required String assignedBy,
  }) async {
    final row = await ApiClient.post('/homework', body: {
      'class_id': classId,
      'subject_id': subjectId,
      'due_date': item.date,
      'description': item.description,
    });
    return HomeworkItem(
      id: row['id'] as String,
      subject: item.subject,
      className: item.className,
      date: item.date,
      description: item.description,
    );
  }

  Future<void> setHomeworkCompletion(String homeworkId, String studentId, bool isCompleted) async {
    await ApiClient.patch('/homework/$homeworkId/completions/$studentId', body: {'is_completed': isCompleted});
  }

  // --------------------------------------------------------------- timetable

  Future<List<TimetableSlot>> fetchTimetable(
    String classId, {
    required Map<String, String> subjectNamesById,
    required Map<String, String> teacherNamesById,
  }) async {
    final rows = (await ApiClient.get('/timetable-slots', query: {'class_id': classId})) as List;
    return rows.map((r) {
      final subjectId = r['subject_id'] as String?;
      final teacherId = r['teacher_id'] as String?;
      final subjectName = subjectId != null ? (subjectNamesById[subjectId] ?? '') : ((r['label'] as String?) ?? '-');
      final teacherName = teacherId != null ? (teacherNamesById[teacherId] ?? '-') : '-';
      return TimetableSlot(
        id: r['id'] as String,
        time: '${_shortTime(r['start_time'] as String)} - ${_shortTime(r['end_time'] as String)}',
        subject: subjectName,
        teacher: teacherName,
      );
    }).toList();
  }

  Future<TimetableSlot> addTimetableSlot(
    String classId,
    TimetableSlot slot, {
    String? subjectId,
    String? teacherId,
    required int sortOrder,
  }) async {
    final (start, end) = _parseTimeRange(slot.time);
    final row = await ApiClient.post('/timetable-slots', body: {
      'class_id': classId,
      'start_time': start,
      'end_time': end,
      'subject_id': subjectId,
      'teacher_id': teacherId,
      'label': subjectId == null ? slot.subject : null,
      'sort_order': sortOrder,
    });
    return TimetableSlot(id: row['id'] as String, time: slot.time, subject: slot.subject, teacher: slot.teacher);
  }

  Future<void> updateTimetableSlot(String slotId, TimetableSlot slot, {String? subjectId, String? teacherId}) async {
    final (start, end) = _parseTimeRange(slot.time);
    await ApiClient.patch('/timetable-slots/$slotId', body: {
      'start_time': start,
      'end_time': end,
      'subject_id': subjectId,
      'teacher_id': teacherId,
      'label': subjectId == null ? slot.subject : null,
    });
  }

  Future<void> deleteTimetableSlot(String slotId) async {
    await ApiClient.delete('/timetable-slots/$slotId');
  }

  // ------------------------------------------------------------ marks/exams

  Future<List<MarksItem>> fetchMarks(String studentId, Map<String, String> subjectNamesById) async {
    final rows = (await ApiClient.get('/marks', query: {'student_id': studentId})) as List;
    return rows
        .map((r) => MarksItem(
              id: r['id'] as String,
              subject: subjectNamesById[r['subject_id']] ?? '',
              marksObtained: (r['marks_obtained'] as num).round(),
              totalMarks: (r['total_marks'] as num).round(),
              grade: (r['grade'] as String?) ?? '',
            ))
        .toList();
  }

  // ------------------------------------------------------------ online tests

  Future<List<OnlineTestItem>> fetchOnlineTests(
    String classId, {
    required Map<String, String> subjectNamesById,
    String? forStudentId,
  }) async {
    final rows = (await ApiClient.get('/online-tests', query: {'class_id': classId})) as List;
    var scoreByTestId = const <String, num>{};
    if (forStudentId != null) {
      final scores = (await ApiClient.get('/online-tests/scores', query: {'student_id': forStudentId})) as List;
      scoreByTestId = {
        for (final s in scores)
          if (s['score_obtained'] != null) s['test_id'] as String: s['score_obtained'] as num,
      };
    }
    return rows
        .map((r) => OnlineTestItem(
              id: r['id'] as String,
              title: r['title'] as String,
              subject: subjectNamesById[r['subject_id']] ?? '',
              date: r['test_date'] as String,
              durationMinutes: (r['duration_minutes'] as num).round(),
              totalMarks: (r['total_marks'] as num).round(),
              scoreObtained: scoreByTestId[r['id']]?.round(),
            ))
        .toList();
  }

  Future<void> submitOnlineTestScore(String testId, String studentId, int score) async {
    await ApiClient.post('/online-tests/$testId/scores', body: {
      'student_id': studentId,
      'score_obtained': score,
    });
  }

  // ----------------------------------------------------------------remarks

  Future<List<RemarkItem>> fetchRemarks(Map<String, String> studentNameById) async {
    final rows = (await ApiClient.get('/remarks')) as List;
    return rows
        .map((r) => RemarkItem(
              id: r['id'] as String,
              studentId: r['student_id'] as String,
              studentName: studentNameById[r['student_id']] ?? 'Unknown',
              remark: r['remark'] as String,
              type: (r['type'] as String) == 'positive' ? 'Positive' : 'Needs Improvement',
              date: r['remark_date'] as String,
            ))
        .toList();
  }

  Future<RemarkItem> addRemark(RemarkItem remark, {required String teacherId}) async {
    final row = await ApiClient.post('/remarks', body: {
      'student_id': remark.studentId,
      'remark': remark.remark,
      'type': remark.type == 'Positive' ? 'positive' : 'needs_improvement',
    });
    return RemarkItem(
      id: row['id'] as String,
      studentId: remark.studentId,
      studentName: remark.studentName,
      remark: remark.remark,
      type: remark.type,
      date: (row['remark_date'] as String),
    );
  }

  // ------------------------------------------------------------ attendance

  Future<List<AttendanceRecord>> fetchTodayAttendance(List<StudentModel> classStudents, String classId) async {
    final rows = (await ApiClient.get('/attendance', query: {'class_id': classId})) as List;
    final statusByStudent = {for (final r in rows) r['student_id'] as String: r['status'] as String};

    return classStudents
        .map((s) => AttendanceRecord(
              student: s,
              status: statusByStudent[s.id] == 'absent' ? AttendanceStatus.absent : AttendanceStatus.present,
            ))
        .toList();
  }

  Future<void> setAttendance(String studentId, String classId, AttendanceStatus status, String markedBy) async {
    await ApiClient.put('/attendance', body: {
      'student_id': studentId,
      'class_id': classId,
      'status': status == AttendanceStatus.absent ? 'absent' : 'present',
    });
  }

  /// Class-incharge-only attendance PDF report. The backend independently
  /// re-verifies the caller is the incharge teacher of [classId] — this is
  /// not a client-side-only restriction (see backend's isInchargeOfClass).
  Future<Uint8List> downloadAttendanceReport({
    required String classId,
    required DateTime from,
    required DateTime to,
    required String mode, // 'summary' | 'detailed'
  }) {
    String iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return ApiClient.getBytes('/attendance-reports/pdf', query: {
      'class_id': classId,
      'from': iso(from),
      'to': iso(to),
      'mode': mode,
    });
  }
}
