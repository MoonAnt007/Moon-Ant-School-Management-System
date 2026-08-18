import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Super-Admin-only, read-only. Every row is a school/admin lifecycle event
/// or an admin/super-admin login/logout — never student or parent data (see
/// backend/src/lib/audit.ts).
class PlatformAuditLogScreen extends StatelessWidget {
  const PlatformAuditLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<SuperAdminDataProvider>();
    final entries = data.recentActivity;

    return FeatureScaffold(
      title: 'Audit Logs',
      maxContentWidth: 800,
      onRefresh: data.refreshActivity,
      body: entries.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.receipt_long_outlined,
              message: 'No audit log entries yet.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final e = entries[i];
                return Card(
                  child: ListTile(
                    leading: Icon(
                      e.actorType == 'platform_admin'
                          ? Icons.shield_outlined
                          : Icons.badge_outlined,
                      color: AppColors.tileAuditLogs,
                    ),
                    title: Text(
                      e.action.replaceAll('_', ' ').replaceAll('.', ' '),
                    ),
                    subtitle: Text(
                      '${e.actorLabel}${e.targetLabel != null ? ' → ${e.targetLabel}' : ''}',
                    ),
                    trailing: Text(
                      '${e.createdAt.day}/${e.createdAt.month} ${e.createdAt.hour.toString().padLeft(2, '0')}:${e.createdAt.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
