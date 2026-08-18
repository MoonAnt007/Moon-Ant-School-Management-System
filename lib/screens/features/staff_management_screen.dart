import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

const _createNewClassValue = '__create_new_class__';

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final teachers = data.teachers
        .where((t) => t.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return FeatureScaffold(
      title: 'Staff Management',
      onRefresh: data.refresh,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileStaff,
        onPressed: () => _showTeacherForm(context, data),
        child: const Icon(
          Icons.person_add_alt_1_outlined,
          color: AppColors.white,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search staff...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: teachers.isEmpty
                ? const RefreshableEmptyState(
                    icon: Icons.badge_outlined,
                    message: 'No staff found.',
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: teachers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final t = teachers[i];
                      return Card(
                        child: ListTile(
                          onTap: () =>
                              _showTeacherForm(context, data, existing: t),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.tileStaff,
                            child: Text(
                              t.name.substring(0, 1),
                              style: const TextStyle(
                                color: AppColors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            t.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('${t.subject} • ${t.designation}'),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (t.classIncharge != null
                                          ? AppColors.success
                                          : AppColors.inkSoft)
                                      .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              t.classIncharge ?? 'No class',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: t.classIncharge != null
                                    ? AppColors.success
                                    : AppColors.inkSoft,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showTeacherForm(
    BuildContext context,
    AppDataProvider data, {
    TeacherModel? existing,
  }) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final emailController = TextEditingController(text: existing?.email ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final subjectController = TextEditingController(
      text: existing?.subject ?? '',
    );
    final designationController = TextEditingController(
      text: existing?.designation ?? 'Teacher',
    );
    String? selectedClass = existing?.classIncharge;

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
                  existing == null ? 'Add Staff' : 'Edit Staff',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(hintText: 'Full name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  decoration: const InputDecoration(hintText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: subjectController,
                  decoration: const InputDecoration(hintText: 'Subject'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: designationController,
                  decoration: const InputDecoration(hintText: 'Designation'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: selectedClass,
                  decoration: const InputDecoration(hintText: 'Class Incharge'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None'),
                    ),
                    ...data.classSections.map(
                      (c) =>
                          DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ),
                    const DropdownMenuItem<String?>(
                      value: _createNewClassValue,
                      child: Text('+ Create new classroom...'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v == _createNewClassValue) {
                      _promptCreateClassroom(
                        context,
                        data,
                        (section) =>
                            setSheetState(() => selectedClass = section),
                      );
                    } else {
                      setSheetState(() => selectedClass = v);
                    }
                  },
                ),
                const SizedBox(height: 6),
                const Text(
                  'Assigning a class here removes it from its current incharge, if any.',
                  style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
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
                            () => data.deleteTeacher(existing),
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                    if (existing != null) const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          if (nameController.text.trim().isEmpty ||
                              phoneController.text.trim().isEmpty)
                            return;
                          if (existing != null) {
                            existing
                              ..name = nameController.text.trim()
                              ..email = emailController.text.trim()
                              ..phone = phoneController.text.trim()
                              ..subject = subjectController.text.trim()
                              ..designation = designationController.text.trim()
                              ..classIncharge = selectedClass;
                            await runFormSubmit(
                              context,
                              () => data.saveTeacherEdits(existing),
                            );
                          } else {
                            try {
                              final temporaryPassword = await data.addTeacher(
                                TeacherModel(
                                  id: '',
                                  name: nameController.text.trim(),
                                  email: emailController.text.trim(),
                                  phone: phoneController.text.trim(),
                                  subject: subjectController.text.trim(),
                                  designation: designationController.text
                                      .trim(),
                                  classIncharge: selectedClass,
                                ),
                              );
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) => AlertDialog(
                                  title: const Text('Staff account created'),
                                  content: Text(
                                    'Temporary password for ${phoneController.text.trim()}:\n\n$temporaryPassword\n\n'
                                    'Share this with the teacher — they should change it after their first login.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Done'),
                                    ),
                                  ],
                                ),
                              );
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Could not save: $e')),
                                );
                              }
                            }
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
      ),
    );
  }

  Future<void> _promptCreateClassroom(
    BuildContext context,
    AppDataProvider data,
    void Function(String section) onCreated,
  ) async {
    final nameController = TextEditingController();
    final sectionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Classroom'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Class name (e.g. Class 6)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sectionController,
              decoration: const InputDecoration(hintText: 'Section (e.g. A)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isEmpty ||
                  sectionController.text.trim().isEmpty)
                return;
              Navigator.pop(context, true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final name = nameController.text.trim();
    final section = sectionController.text.trim();
    await data.addClassroom(name, section);
    if (!context.mounted) return;
    onCreated('$name - $section');
  }
}
