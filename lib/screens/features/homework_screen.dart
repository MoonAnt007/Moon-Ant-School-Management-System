import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/feature_scaffold.dart';

class HomeworkScreen extends StatelessWidget {
  const HomeworkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final isTeacher = context.watch<AuthProvider>().role == UserRole.teacher;
    final items = data.homework;

    return FeatureScaffold(
      title: 'Homework',
      onRefresh: data.refresh,
      floatingActionButton: isTeacher
          ? FloatingActionButton(
              backgroundColor: AppColors.tileHomework,
              onPressed: () => _showAddHomeworkSheet(context, data),
              child: const Icon(Icons.add, color: AppColors.white),
            )
          : null,
      body: items.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.menu_book_outlined,
              message: 'No homework assigned yet.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final item = items[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tileHomework,
                      child: const Icon(
                        Icons.menu_book_outlined,
                        color: AppColors.white,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      '${item.subject} • ${item.className}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${item.date}\n${item.description}'),
                    isThreeLine: true,
                    trailing: isTeacher
                        ? null
                        : Checkbox(
                            value: item.isCompleted,
                            activeColor: AppColors.success,
                            onChanged: (_) => data.toggleHomeworkComplete(item),
                          ),
                  ),
                );
              },
            ),
    );
  }

  void _showAddHomeworkSheet(BuildContext context, AppDataProvider data) {
    final subjectController = TextEditingController();
    final classController = TextEditingController(text: 'VIII - A');
    final dateController = TextEditingController();
    final descController = TextEditingController();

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
              'Upload Homework',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: subjectController,
              decoration: const InputDecoration(hintText: 'Subject'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: classController,
              decoration: const InputDecoration(hintText: 'Class & Section'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dateController,
              decoration: const InputDecoration(hintText: 'Date (YYYY-MM-DD)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Description'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                if (subjectController.text.isEmpty ||
                    descController.text.isEmpty)
                  return;
                runFormSubmit(
                  context,
                  () => data.addHomework(
                    HomeworkItem(
                      subject: subjectController.text,
                      className: classController.text,
                      date: dateController.text.isEmpty
                          ? 'Today'
                          : dateController.text,
                      description: descController.text,
                    ),
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
