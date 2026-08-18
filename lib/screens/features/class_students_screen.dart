import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/feature_scaffold.dart';
import '../../widgets/student_detail_dialog.dart';

/// Student roster for a single classroom — reached only after a classroom
/// has been picked from [ClassListScreen] or the Class Incharge list.
class ClassStudentsScreen extends StatefulWidget {
  final String classSection;

  const ClassStudentsScreen({super.key, required this.classSection});

  @override
  State<ClassStudentsScreen> createState() => _ClassStudentsScreenState();
}

class _ClassStudentsScreenState extends State<ClassStudentsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();
    final isAdmin = auth.role == UserRole.admin;
    final incharge = data.inchargeOf(widget.classSection);
    final isInchargeTeacher =
        auth.role == UserRole.teacher && incharge?.id == auth.profileId;
    final students = data
        .studentsIn(widget.classSection)
        .where((s) => s.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.classSection)),
      floatingActionButton: (isAdmin || isInchargeTeacher)
          ? FloatingActionButton(
              backgroundColor: AppColors.tileStudents,
              onPressed: () => _showStudentForm(context, data),
              child: const Icon(
                Icons.person_add_alt_1_outlined,
                color: AppColors.white,
              ),
            )
          : null,
      body: ResponsiveCenter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: AppColors.brandYellowPale,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.person_outline,
                    color: AppColors.brandYellowDark,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    incharge != null
                        ? 'Class Incharge: ${incharge.name}'
                        : 'No incharge assigned yet',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search student...',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => runRefresh(context, data.refresh),
                child: students.isEmpty
                    ? const RefreshableEmptyState(
                        icon: Icons.groups_outlined,
                        message: 'No students found.',
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: students.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final s = students[i];
                          return ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.tileStudents,
                              child: Icon(Icons.person, color: AppColors.white),
                            ),
                            title: Text(
                              s.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'Roll No: ${s.rollNo}  •  Reg No: ${s.regNo}',
                            ),
                            onTap: () => showStudentDetailDialog(context, s),
                            trailing: isAdmin
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () => _showStudentForm(
                                      context,
                                      data,
                                      existing: s,
                                    ),
                                  )
                                : isInchargeTeacher
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.person_add_alt_1_outlined,
                                      size: 20,
                                    ),
                                    tooltip: 'Create parent login',
                                    onPressed: () => _showCreateParentLoginForm(
                                      context,
                                      data,
                                      s,
                                    ),
                                  )
                                : null,
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateParentLoginForm(
    BuildContext context,
    AppDataProvider data,
    StudentModel student,
  ) {
    final nameController = TextEditingController(text: student.fatherName);
    final phoneController = TextEditingController(text: student.fatherPhone);

    showResponsiveFormSheet(
      context: context,
      builder: (context) => Padding(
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
              const Text(
                'Create Parent Login',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'For: ${student.name}',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(hintText: "Parent's name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: "Parent's phone"),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.trim().isEmpty ||
                        phoneController.text.trim().isEmpty)
                      return;
                    try {
                      final temporaryPassword = await data.addParentAccount(
                        student,
                        name: nameController.text.trim(),
                        phone: phoneController.text.trim(),
                      );
                      if (!context.mounted) return;
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (context) => AlertDialog(
                          title: const Text('Parent account created'),
                          content: Text(
                            'Temporary password for ${phoneController.text.trim()}:\n\n$temporaryPassword\n\n'
                            'Share this with the parent — they should change it after their first login.',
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
                          SnackBar(content: Text('Could not create login: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Create Login'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStudentForm(
    BuildContext context,
    AppDataProvider data, {
    StudentModel? existing,
  }) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final rollNoController = TextEditingController(
      text: existing?.rollNo ?? '',
    );
    final regNoController = TextEditingController(text: existing?.regNo ?? '');
    final fatherNameController = TextEditingController(
      text: existing?.fatherName ?? '',
    );
    final motherNameController = TextEditingController(
      text: existing?.motherName ?? '',
    );
    final dobController = TextEditingController(text: existing?.dob ?? '');
    final addressController = TextEditingController(
      text: existing?.address ?? '',
    );
    final fatherPhoneController = TextEditingController(
      text: existing?.fatherPhone ?? '',
    );

    showResponsiveFormSheet(
      context: context,
      builder: (context) => Padding(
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
                existing == null ? 'Add Student' : 'Edit Student',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Class: ${widget.classSection}',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(hintText: 'Full name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rollNoController,
                decoration: const InputDecoration(hintText: 'Roll No'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: regNoController,
                decoration: const InputDecoration(hintText: 'Reg No'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: fatherNameController,
                decoration: const InputDecoration(hintText: "Father's name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: motherNameController,
                decoration: const InputDecoration(hintText: "Mother's name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dobController,
                decoration: const InputDecoration(
                  hintText: 'Date of birth (YYYY-MM-DD)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: fatherPhoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: "Father's phone"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressController,
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'Address'),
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
                          () => data.deleteStudent(existing),
                        ),
                        child: const Text('Delete'),
                      ),
                    ),
                  if (existing != null) const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (nameController.text.trim().isEmpty ||
                            rollNoController.text.trim().isEmpty)
                          return;
                        final parts = widget.classSection.split(' - ');
                        final className = parts.isNotEmpty
                            ? parts[0]
                            : widget.classSection;
                        final section = parts.length > 1 ? parts[1] : '';
                        if (existing != null) {
                          existing
                            ..name = nameController.text.trim()
                            ..rollNo = rollNoController.text.trim()
                            ..regNo = regNoController.text.trim()
                            ..fatherName = fatherNameController.text.trim()
                            ..motherName = motherNameController.text.trim()
                            ..dob = dobController.text.trim()
                            ..address = addressController.text.trim()
                            ..fatherPhone = fatherPhoneController.text.trim();
                          runFormSubmit(
                            context,
                            () => data.saveStudentEdits(existing),
                          );
                        } else {
                          runFormSubmit(
                            context,
                            () => data.addStudent(
                              StudentModel(
                                id: 's${DateTime.now().millisecondsSinceEpoch}',
                                name: nameController.text.trim(),
                                className: className,
                                section: section,
                                rollNo: rollNoController.text.trim(),
                                regNo: regNoController.text.trim(),
                                fatherName: fatherNameController.text.trim(),
                                motherName: motherNameController.text.trim(),
                                dob: dobController.text.trim(),
                                address: addressController.text.trim(),
                                fatherPhone: fatherPhoneController.text.trim(),
                              ),
                            ),
                            successMessage:
                                'Student added successfully to Class ${widget.classSection}.',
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
