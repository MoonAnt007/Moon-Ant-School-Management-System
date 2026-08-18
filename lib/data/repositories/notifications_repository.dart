import '../../core/api_client.dart';
import '../../models/app_models.dart';

/// Notification content plus per-user read state. The backend already scopes
/// which notifications a given user can see (by school/role/class/direct
/// target) and includes `is_read` directly in each row.
class NotificationsRepository {
  String _timeAgo(String createdAt) {
    final created = DateTime.parse(createdAt);
    final diff = DateTime.now().difference(created);
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  Future<List<NotificationItem>> fetchNotifications(String myProfileId) async {
    final rows = (await ApiClient.get('/notifications')) as List;
    return rows
        .map((r) => NotificationItem(
              id: r['id'] as String,
              title: r['title'] as String,
              message: r['message'] as String,
              time: _timeAgo(r['created_at'] as String),
              isRead: r['is_read'] as bool? ?? false,
            ))
        .toList();
  }

  Future<void> markRead(String notificationId) async {
    await ApiClient.post('/notifications/$notificationId/read');
  }
}
