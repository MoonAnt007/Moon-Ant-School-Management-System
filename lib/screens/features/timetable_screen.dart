import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/feature_scaffold.dart';
import 'class_list_screen.dart';

/// Entry point for Time Table. Parents go straight to their own child's
/// class; teachers and admins pick a classroom first from the classroom
/// list — the schedule itself is never shown until one is chosen.
class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final data = context.watch<AppDataProvider>();

    if (auth.role == UserRole.parent) {
      final section =
          '${data.primaryStudent.className} - ${data.primaryStudent.section}';
      return ClassTimetableScreen(classSection: section);
    }

    return ClassListScreen(
      title: 'Time Table',
      icon: Icons.calendar_view_week_outlined,
      color: AppColors.tileTimetable,
      detailBuilder: (section) => ClassTimetableScreen(classSection: section),
    );
  }
}

/// A classroom's weekly schedule (one schedule per class, not split per
/// weekday). Admins can add, edit and delete periods here.
class ClassTimetableScreen extends StatelessWidget {
  final String classSection;

  const ClassTimetableScreen({super.key, required this.classSection});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final isAdmin = context.watch<AuthProvider>().role == UserRole.admin;
    final slots = data.timetableFor(classSection);

    return Scaffold(
      appBar: AppBar(title: Text('Time Table • $classSection')),
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              backgroundColor: AppColors.tileTimetable,
              onPressed: () => _showSlotForm(context, data),
              child: const Icon(Icons.add, color: AppColors.white),
            )
          : null,
      body: ResponsiveCenter(
        child: RefreshIndicator(
          onRefresh: () => runRefresh(context, data.refresh),
          child: slots.isEmpty
              ? const RefreshableEmptyState(
                  icon: Icons.calendar_view_week_outlined,
                  message: 'No periods added yet.',
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: slots.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final slot = slots[i];
                    final isBreak = slot.teacher == '-';
                    return Card(
                      color: isBreak
                          ? AppColors.brandYellowPale
                          : AppColors.white,
                      child: ListTile(
                        leading: Icon(
                          isBreak
                              ? Icons.free_breakfast_outlined
                              : Icons.menu_book_outlined,
                          color: AppColors.tileTimetable,
                        ),
                        title: Text(
                          slot.subject,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: isBreak ? null : Text(slot.teacher),
                        trailing: Wrap(
                          spacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              slot.time,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft,
                              ),
                            ),
                            if (isAdmin)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _showSlotForm(
                                  context,
                                  data,
                                  existing: slot,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  void _showSlotForm(
    BuildContext context,
    AppDataProvider data, {
    TimetableSlot? existing,
  }) {
    final timeController = TextEditingController(text: existing?.time ?? '');
    final subjectController = TextEditingController(
      text: existing?.subject ?? '',
    );
    final teacherNames = ['-', ...data.teachers.map((t) => t.name)];
    var selectedTeacher = existing?.teacher ?? teacherNames.first;
    if (!teacherNames.contains(selectedTeacher))
      teacherNames.add(selectedTeacher);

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null ? 'Add Period' : 'Edit Period',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: timeController,
                decoration: const InputDecoration(
                  hintText: 'Time (e.g. 09:00 - 09:45)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subjectController,
                decoration: const InputDecoration(
                  hintText: 'Subject (or Break / Lunch)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedTeacher,
                decoration: const InputDecoration(hintText: 'Teacher'),
                items: teacherNames
                    .map(
                      (n) => DropdownMenuItem(
                        value: n,
                        child: Text(n == '-' ? 'None (Break/Lunch)' : n),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setSheetState(() => selectedTeacher = v!),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  if (existing != null)
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                        ),
                        onPressed: () => runFormSubmit(
                          context,
                          () =>
                              data.deleteTimetableSlot(classSection, existing),
                        ),
                        child: const Text('Delete'),
                      ),
                    ),
                  if (existing != null) const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (timeController.text.trim().isEmpty ||
                            subjectController.text.trim().isEmpty)
                          return;
                        if (existing != null) {
                          existing
                            ..time = timeController.text.trim()
                            ..subject = subjectController.text.trim()
                            ..teacher = selectedTeacher;
                          runFormSubmit(
                            context,
                            () => data.saveTimetableSlotEdits(
                              classSection,
                              existing,
                            ),
                          );
                        } else {
                          runFormSubmit(
                            context,
                            () => data.addTimetableSlot(
                              classSection,
                              TimetableSlot(
                                time: timeController.text.trim(),
                                subject: subjectController.text.trim(),
                                teacher: selectedTeacher,
                              ),
                            ),
                          );
                        }
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
