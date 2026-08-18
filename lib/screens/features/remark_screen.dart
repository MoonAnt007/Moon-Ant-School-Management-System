import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class RemarkScreen extends StatelessWidget {
  const RemarkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final remarks = data.remarks;

    return FeatureScaffold(
      title: 'Remark',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileRemark,
        onPressed: () => _showAddRemarkSheet(context, data),
        child: const Icon(Icons.add, color: AppColors.white),
      ),
      body: remarks.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.rate_review_outlined,
              message: 'No remarks added yet.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: remarks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final r = remarks[i];
                final positive = r.type == 'Positive';
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: positive
                          ? AppColors.success
                          : AppColors.danger,
                      child: Icon(
                        positive
                            ? Icons.thumb_up_outlined
                            : Icons.priority_high,
                        color: AppColors.white,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      r.studentName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${r.remark}\n${r.date}'),
                    isThreeLine: true,
                  ),
                );
              },
            ),
    );
  }

  void _showAddRemarkSheet(BuildContext context, AppDataProvider data) {
    final students = data.students;
    var selectedStudentId = students.first.id;
    var selectedType = 'Positive';
    final remarkController = TextEditingController();

    showResponsiveFormSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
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
                'Add Remark',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedStudentId,
                items: students
                    .map(
                      (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                    )
                    .toList(),
                onChanged: (v) => setState(() => selectedStudentId = v!),
                decoration: const InputDecoration(hintText: 'Student'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                items: const [
                  DropdownMenuItem(value: 'Positive', child: Text('Positive')),
                  DropdownMenuItem(
                    value: 'Needs Improvement',
                    child: Text('Needs Improvement'),
                  ),
                ],
                onChanged: (v) => setState(() => selectedType = v!),
                decoration: const InputDecoration(hintText: 'Type'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: remarkController,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Remark'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  if (remarkController.text.isEmpty) return;
                  final student = students.firstWhere(
                    (s) => s.id == selectedStudentId,
                  );
                  runFormSubmit(
                    context,
                    () => data.addRemark(
                      RemarkItem(
                        studentId: student.id,
                        studentName: student.name,
                        remark: remarkController.text,
                        type: selectedType,
                        date: 'Today',
                      ),
                    ),
                  );
                },
                child: const Text('Save Remark'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
