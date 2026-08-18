import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/roster_repository.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';
import 'class_students_screen.dart';

class ClassInchargeScreen extends StatelessWidget {
  const ClassInchargeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final classSections = data.classSections;

    return FeatureScaffold(
      title: 'Class Incharge',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileClassIncharge,
        onPressed: () => _showClassForm(context, data),
        child: const Icon(Icons.add, color: AppColors.white),
      ),
      body: classSections.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.groups_2_outlined,
              message: 'No classes found.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: classSections.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final section = classSections[i];
                final incharge = data.inchargeOf(section);
                final studentCount = data.studentsIn(section).length;
                final classroom = _findClassroom(data.classrooms, section);
                return Card(
                  child: ListTile(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ClassStudentsScreen(classSection: section),
                      ),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tileClassIncharge,
                      child: const Icon(
                        Icons.class_outlined,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      section,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      incharge != null
                          ? 'Incharge: ${incharge.name}'
                          : 'No incharge assigned',
                      style: TextStyle(
                        color: incharge != null
                            ? AppColors.inkSoft
                            : AppColors.danger,
                      ),
                    ),
                    trailing: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '$studentCount students',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _showClassForm(
                            context,
                            data,
                            existing: classroom,
                            section: section,
                            currentIncharge: incharge,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _showClassForm(
    BuildContext context,
    AppDataProvider data, {
    ClassRow? existing,
    String? section,
    TeacherModel? currentIncharge,
  }) {
    final parts = (existing?.classSection ?? section ?? '').split(' - ');
    final nameController = TextEditingController(
      text: existing?.name ?? (parts.isNotEmpty ? parts[0] : ''),
    );
    final sectionController = TextEditingController(
      text: existing?.section ?? (parts.length > 1 ? parts[1] : ''),
    );
    String? selectedTeacherId = currentIncharge?.id;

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
                  existing == null ? 'Add Classroom' : 'Edit Classroom',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    hintText: 'Class name (e.g. Class 6)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sectionController,
                  decoration: const InputDecoration(
                    hintText: 'Section (e.g. A)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: selectedTeacherId,
                  decoration: const InputDecoration(hintText: 'Class Incharge'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Unassigned'),
                    ),
                    ...data.teachers.map(
                      (t) => DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text(t.name),
                      ),
                    ),
                  ],
                  onChanged: (v) => setSheetState(() => selectedTeacherId = v),
                ),
                if (existing == null) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Assigning an incharge here removes them from their current class, if any.',
                    style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
                  ),
                ],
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
                            () => data.deleteClassroom(existing),
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                    if (existing != null) const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final name = nameController.text.trim();
                          final sectionValue = sectionController.text.trim();
                          if (name.isEmpty || sectionValue.isEmpty) return;
                          await runFormSubmit(context, () async {
                            if (existing != null) {
                              await data.updateClassroom(
                                existing,
                                name,
                                sectionValue,
                              );
                              if (selectedTeacherId != null) {
                                final teacher = data.teachers.firstWhere(
                                  (t) => t.id == selectedTeacherId,
                                );
                                await data.assignClassIncharge(
                                  teacher,
                                  '$name - $sectionValue',
                                );
                              } else if (currentIncharge != null) {
                                await data.assignClassIncharge(
                                  currentIncharge,
                                  null,
                                );
                              }
                            } else {
                              await data.addClassroom(name, sectionValue);
                              if (selectedTeacherId != null) {
                                final teacher = data.teachers.firstWhere(
                                  (t) => t.id == selectedTeacherId,
                                );
                                await data.assignClassIncharge(
                                  teacher,
                                  '$name - $sectionValue',
                                );
                              }
                            }
                          });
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
      ),
    );
  }

  ClassRow? _findClassroom(List<ClassRow> classrooms, String section) {
    for (final c in classrooms) {
      if (c.classSection == section) return c;
    }
    return null;
  }
}
