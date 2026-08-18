import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class LeaveScreen extends StatelessWidget {
  const LeaveScreen({super.key});

  Color _statusColor(LeaveStatus status) {
    switch (status) {
      case LeaveStatus.approved:
        return AppColors.success;
      case LeaveStatus.rejected:
        return AppColors.danger;
      case LeaveStatus.pending:
        return AppColors.brandYellowDark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final requests = data.leaveRequests;

    return FeatureScaffold(
      title: 'Leave',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileLeave,
        onPressed: () => _showApplyLeaveSheet(context, data),
        child: const Icon(Icons.add, color: AppColors.white),
      ),
      body: requests.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.sick_outlined,
              message: 'No leave requests yet.\nTap + to apply for leave.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final r = requests[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.studentName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _statusColor(
                                  r.status,
                                ).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                r.status.name.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _statusColor(r.status),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${r.fromDate}  →  ${r.toDate}',
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(r.reason),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showApplyLeaveSheet(BuildContext context, AppDataProvider data) {
    final fromController = TextEditingController();
    final toController = TextEditingController();
    final reasonController = TextEditingController();

    showResponsiveFormSheet(
      context: context,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Apply for Leave',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: fromController,
              decoration: const InputDecoration(
                hintText: 'From date (YYYY-MM-DD)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: toController,
              decoration: const InputDecoration(
                hintText: 'To date (YYYY-MM-DD)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Reason'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                if (fromController.text.isEmpty ||
                    toController.text.isEmpty ||
                    reasonController.text.isEmpty)
                  return;
                runFormSubmit(
                  context,
                  () => data.submitLeaveRequest(
                    LeaveRequest(
                      studentId: data.primaryStudent.id,
                      studentName: data.primaryStudent.name,
                      fromDate: fromController.text,
                      toDate: toController.text,
                      reason: reasonController.text,
                    ),
                  ),
                );
              },
              child: const Text('Submit Request'),
            ),
          ],
        ),
      ),
    );
  }
}
