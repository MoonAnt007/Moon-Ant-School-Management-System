import '../../core/api_client.dart';
import '../../models/app_models.dart';

class SubstituteRepository {
  LeaveStatus _statusFromString(String s) => switch (s) {
        'approved' => LeaveStatus.approved,
        'rejected' => LeaveStatus.rejected,
        _ => LeaveStatus.pending,
      };

  SubstituteStatus _assignmentStatusFromString(String s) => switch (s) {
        'cancelled' => SubstituteStatus.cancelled,
        'no_substitute_found' => SubstituteStatus.noSubstituteFound,
        _ => SubstituteStatus.active,
      };

  Future<List<TeacherAbsence>> fetchTeacherAbsences({
    String? teacherId,
    required Map<String, String> teacherNamesById,
  }) async {
    final rows = (await ApiClient.get('/teacher-absences', query: {
      if (teacherId != null) 'teacher_id': teacherId,
    })) as List;
    return rows
        .map((r) => TeacherAbsence(
              id: r['id'] as String,
              teacherId: r['teacher_id'] as String,
              teacherName: teacherNamesById[r['teacher_id']] ?? 'Unknown',
              fromDate: r['from_date'] as String,
              toDate: r['to_date'] as String,
              reason: r['reason'] as String,
              status: _statusFromString(r['status'] as String),
            ))
        .toList();
  }

  /// [teacherId] is only honored by the backend when the caller is an admin
  /// (an admin marking a specific teacher absent, auto-approved); a teacher
  /// caller always creates their own pending self-request regardless.
  Future<TeacherAbsence> submitTeacherAbsence({
    String? teacherId,
    required String teacherName,
    required String fromDate,
    required String toDate,
    required String reason,
  }) async {
    final row = await ApiClient.post('/teacher-absences', body: {
      if (teacherId != null) 'teacher_id': teacherId,
      'from_date': fromDate,
      'to_date': toDate,
      'reason': reason,
    });
    return TeacherAbsence(
      id: row['id'] as String,
      teacherId: row['teacher_id'] as String,
      teacherName: teacherName,
      fromDate: row['from_date'] as String,
      toDate: row['to_date'] as String,
      reason: reason,
      status: _statusFromString(row['status'] as String),
    );
  }

  Future<void> reviewTeacherAbsence(String absenceId, LeaveStatus newStatus) async {
    await ApiClient.post('/teacher-absences/$absenceId/review', body: {
      'status': newStatus == LeaveStatus.approved ? 'approved' : 'rejected',
    });
  }

  SubstituteAssignment _assignmentFromRow(Map row) => SubstituteAssignment(
        id: row['id'] as String,
        classId: row['class_id'] as String,
        classSection: '${row['class']['name']} - ${row['class']['section']}',
        assignmentDate: row['assignment_date'] as String,
        regularTeacherName: (row['regular_teacher']?['name'] as String?) ?? 'Unknown',
        substituteTeacherId: row['substitute_teacher_id'] as String?,
        substituteTeacherName: row['substitute_teacher']?['name'] as String?,
        status: _assignmentStatusFromString(row['status'] as String),
        assignmentMethod: row['assignment_method'] as String? ?? 'auto',
      );

  /// Today-and-future ACTIVE assignments where the caller is the substitute
  /// — powers the teacher dashboard badge and the substitute-duty screen.
  Future<List<SubstituteAssignment>> fetchMyAssignments() async {
    final rows = (await ApiClient.get('/attendance-assignments/mine')) as List;
    return rows.map((r) => _assignmentFromRow(r as Map)).toList();
  }

  /// Admin coverage view for one date (defaults to today server-side).
  Future<List<SubstituteAssignment>> fetchCoverage({String? date}) async {
    final rows = (await ApiClient.get('/attendance-assignments', query: {
      if (date != null) 'date': date,
    })) as List;
    return rows.map((r) => _assignmentFromRow(r as Map)).toList();
  }

  Future<SubstituteAssignment> reassignSubstitute(String assignmentId, String? substituteTeacherId) async {
    final row = await ApiClient.patch('/attendance-assignments/$assignmentId', body: {
      'substitute_teacher_id': substituteTeacherId,
    });
    return _assignmentFromRow(row as Map);
  }

  Future<SubstituteAssignment> cancelAssignment(String assignmentId) async {
    final row = await ApiClient.patch('/attendance-assignments/$assignmentId', body: {
      'status': 'cancelled',
    });
    return _assignmentFromRow(row as Map);
  }
}
