import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Entry point for class-scoped features (Students, Time Table, ...): shows
/// every classroom, in the same classroom order used across the app, and
/// only pushes to [detailBuilder]'s screen once one is tapped — the detail
/// itself is never shown until a classroom has been picked.
class ClassListScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget Function(String classSection) detailBuilder;

  const ClassListScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.detailBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final classSections = data.classSections;

    return FeatureScaffold(
      title: title,
      onRefresh: data.refresh,
      body: classSections.isEmpty
          ? RefreshableEmptyState(icon: icon, message: 'No classes found.')
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: classSections.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final section = classSections[i];
                final incharge = data.inchargeOf(section);
                final studentCount = data.studentsIn(section).length;
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color,
                      child: Icon(icon, color: AppColors.white, size: 20),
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
                    trailing: Text(
                      '$studentCount students',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => detailBuilder(section)),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
