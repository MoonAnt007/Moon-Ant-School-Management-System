import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import 'class_list_screen.dart';
import 'class_students_screen.dart';

/// Entry point for Students: shows the classroom list first, and only opens
/// a class's roster once that classroom has been tapped.
class StudentsScreen extends StatelessWidget {
  const StudentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ClassListScreen(
      title: 'Students',
      icon: Icons.groups_outlined,
      color: AppColors.tileStudents,
      detailBuilder: (section) => ClassStudentsScreen(classSection: section),
    );
  }
}
