import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Shared by both roles (spec section 3/4: "Substitute" is an assignment,
/// not a new auth role — reuse existing teacher/admin roles here too):
/// a teacher sees their own absence requests plus today's/upcoming active
/// substitute-duty assignments; an admin sees every absence request in the
/// school and can approve/reject pending ones or mark any teacher absent
/// directly (auto-approved, triggers automatic substitute search
/// immediately — see AppDataProvider.submitTeacherAbsence).
class TeacherAbsenceScreen extends StatelessWidget {
  const TeacherAbsenceScreen({super.key});

  Color _statusColor(LeaveStatus status) => switch (status) {
        LeaveStatus.approved => AppColors.success,
        LeaveStatus.rejected => AppColors.danger,
        LeaveStatus.pending => AppColors.brandYellowDark,
      };

  Future<void> _handleReview(
    BuildContext context,
    AppDataProvider data,
    TeacherAbsence absence,
    LeaveStatus status,
  ) async {
    try {
      await data.reviewTeacherAbsence(absence, status);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();
    final isAdmin = auth.role == UserRole.admin;
    final absences = data.teacherAbsences;
    final myAssignments = data.mySubstituteAssignments;

    return FeatureScaffold(
      title: 'Substitute Attendance',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileSubstitute,
        onPressed: () => _showRequestSheet(context, data, isAdmin: isAdmin),
        child: const Icon(Icons.add, color: AppColors.white),
      ),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          if (!isAdmin && myAssignments.isNotEmpty) ...[
            const Text(
              'My Substitute Assignments',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 8),
            ...myAssignments.map((a) => _AssignmentCard(assignment: a)),
            const SizedBox(height: 16),
          ],
          Text(
            isAdmin ? 'Absence Requests' : 'My Absence Requests',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (absences.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No absence requests yet.', style: TextStyle(color: AppColors.inkSoft)),
              ),
            )
          else
            ...absences.map(
              (a) => _AbsenceCard(
                absence: a,
                statusColor: _statusColor(a.status),
                showTeacherName: isAdmin,
                canReview: isAdmin && a.status == LeaveStatus.pending,
                onApprove: () => _handleReview(context, data, a, LeaveStatus.approved),
                onReject: () => _handleReview(context, data, a, LeaveStatus.rejected),
              ),
            ),
        ],
      ),
    );
  }

  void _showRequestSheet(BuildContext context, AppDataProvider data, {required bool isAdmin}) {
    final fromController = TextEditingController();
    final toController = TextEditingController();
    final reasonController = TextEditingController();
    String? selectedTeacherId = isAdmin && data.teachers.isNotEmpty ? data.teachers.first.id : null;

    showResponsiveFormSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAdmin ? 'Mark Teacher Absent' : 'Request Leave',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                if (isAdmin) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedTeacherId,
                    decoration: const InputDecoration(hintText: 'Teacher'),
                    items: data.teachers
                        .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                        .toList(),
                    onChanged: (v) => setSheetState(() => selectedTeacherId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: fromController,
                  decoration: const InputDecoration(hintText: 'From date (YYYY-MM-DD)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: toController,
                  decoration: const InputDecoration(hintText: 'To date (YYYY-MM-DD)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonController,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Reason'),
                ),
                if (isAdmin) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'This immediately marks the teacher absent and automatically searches for a substitute for any class they are incharge of.',
                    style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
                  ),
                ] else ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Your request needs admin approval before a substitute is searched for.',
                    style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    if (fromController.text.isEmpty || toController.text.isEmpty || reasonController.text.isEmpty) {
                      return;
                    }
                    if (isAdmin && selectedTeacherId == null) return;
                    final teacherName = isAdmin
                        ? data.teachers.firstWhere((t) => t.id == selectedTeacherId).name
                        : (context.read<AuthProvider>().currentUser?.name ?? '');
                    runFormSubmit(
                      context,
                      () => data.submitTeacherAbsence(
                        teacherId: isAdmin ? selectedTeacherId : null,
                        teacherName: teacherName,
                        fromDate: fromController.text,
                        toDate: toController.text,
                        reason: reasonController.text,
                      ),
                    );
                  },
                  child: Text(isAdmin ? 'Mark Absent' : 'Submit Request'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  final SubstituteAssignment assignment;

  const _AssignmentCard({required this.assignment});

  @override
  Widget build(BuildContext context) {
    // UTC-based, matching the backend's today() convention (see
    // AppDataProvider.todayIso) — not local device time.
    final isToday = assignment.assignmentDate == AppDataProvider.todayIso();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    assignment.classSection,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'ACTIVE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.success),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Regular Teacher: ${assignment.regularTeacherName}',
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 13)),
            Text('Date: ${assignment.assignmentDate}', style: const TextStyle(color: AppColors.inkSoft, fontSize: 13)),
            Text(
              assignment.assignmentMethod == 'manual' ? 'Assignment: Manual (Admin)' : 'Assignment: Automatic Substitute',
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 13),
            ),
            if (isToday) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.attendance),
                  child: const Text('TAKE ATTENDANCE'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AbsenceCard extends StatelessWidget {
  final TeacherAbsence absence;
  final Color statusColor;
  final bool showTeacherName;
  final bool canReview;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _AbsenceCard({
    required this.absence,
    required this.statusColor,
    required this.showTeacherName,
    required this.canReview,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    showTeacherName ? absence.teacherName : '${absence.fromDate}  →  ${absence.toDate}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    absence.status.name.toUpperCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (showTeacherName)
              Text('${absence.fromDate}  →  ${absence.toDate}', style: const TextStyle(color: AppColors.inkSoft, fontSize: 13)),
            const SizedBox(height: 4),
            Text(absence.reason),
            if (canReview) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                      ),
                      onPressed: onReject,
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(onPressed: onApprove, child: const Text('Approve')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
