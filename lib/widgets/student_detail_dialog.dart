import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../models/app_models.dart';

void showStudentDetailDialog(BuildContext context, StudentModel s) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(s.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _detailRow('Class & Section', '${s.className} - ${s.section}'),
          _detailRow('Roll No', s.rollNo),
          _detailRow('Reg No', s.regNo),
          _detailRow('Father Name', s.fatherName),
          _detailRow('Mother Name', s.motherName),
          _detailRow('Date of Birth', s.dob),
          _detailRow('Father Phone', s.fatherPhone),
          _detailRow('Address', s.address),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    ),
  );
}

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(color: AppColors.ink, fontSize: 13),
        children: [
          TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          TextSpan(text: value),
        ],
      ),
    ),
  );
}
