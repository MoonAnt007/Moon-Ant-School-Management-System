import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final items = data.notifications;

    return FeatureScaffold(
      title: 'Notifications',
      onRefresh: data.refresh,
      body: items.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.notifications_none,
              message: 'No notifications yet.',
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
                    onTap: () => data.markNotificationRead(item),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.tileNotifications.withValues(
                        alpha: item.isRead ? 0.4 : 1,
                      ),
                      child: const Icon(
                        Icons.campaign_outlined,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      item.title,
                      style: TextStyle(
                        fontWeight: item.isRead
                            ? FontWeight.w500
                            : FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(item.message),
                    trailing: Text(
                      item.time,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
    );
  }
}
