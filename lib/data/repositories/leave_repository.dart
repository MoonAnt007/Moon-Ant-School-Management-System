import '../../core/api_client.dart';
import '../../models/app_models.dart';

class LeaveRepository {
  Future<List<LeaveRequest>> fetchLeaveRequests(Map<String, String> studentNameById) async {
    final rows = (await ApiClient.get('/leave-requests')) as List;
    return rows
        .map((r) => LeaveRequest(
              id: r['id'] as String,
              studentId: r['student_id'] as String,
              studentName: studentNameById[r['student_id']] ?? 'Unknown',
              fromDate: r['from_date'] as String,
              toDate: r['to_date'] as String,
              reason: r['reason'] as String,
              status: _statusFromString(r['status'] as String),
            ))
        .toList();
  }

  Future<LeaveRequest> submitLeaveRequest(LeaveRequest request, {required String requestedBy}) async {
    final row = await ApiClient.post('/leave-requests', body: {
      'student_id': request.studentId,
      'from_date': request.fromDate,
      'to_date': request.toDate,
      'reason': request.reason,
    });
    return LeaveRequest(
      id: row['id'] as String,
      studentId: request.studentId,
      studentName: request.studentName,
      fromDate: request.fromDate,
      toDate: request.toDate,
      reason: request.reason,
    );
  }

  Future<void> reviewLeaveRequest(String leaveId, LeaveStatus newStatus) async {
    await ApiClient.post('/leave-requests/$leaveId/review', body: {
      'status': newStatus == LeaveStatus.approved ? 'approved' : 'rejected',
    });
  }

  LeaveStatus _statusFromString(String s) => switch (s) {
        'approved' => LeaveStatus.approved,
        'rejected' => LeaveStatus.rejected,
        _ => LeaveStatus.pending,
      };
}
