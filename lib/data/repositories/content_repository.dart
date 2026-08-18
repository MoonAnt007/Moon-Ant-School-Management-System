import '../../core/api_client.dart';
import '../../models/app_models.dart';

/// Feed content: banners (editable by admins), plus read-only news/events
/// and calendar feeds.
class ContentRepository {
  String _timeAgo(String createdAt) {
    final created = DateTime.parse(createdAt);
    final diff = DateTime.now().difference(created);
    if (diff.inDays >= 365) return '${(diff.inDays / 365).floor()}y ago';
    if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()} months ago';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    return 'Just now';
  }

  Future<List<BannerItem>> fetchBanners() async {
    final rows = (await ApiClient.get('/banners')) as List;
    return rows
        .map((r) => BannerItem(
              id: r['id'] as String,
              title: r['title'] as String,
              timeAgo: _timeAgo(r['created_at'] as String),
              description: (r['description'] as String?) ?? '',
              gradient: [
                _hexToArgb((r['gradient_start_hex'] as String?) ?? '#6B4C3A'),
                _hexToArgb((r['gradient_end_hex'] as String?) ?? '#3D2B22'),
              ],
            ))
        .toList();
  }

  /// Converts "#RRGGBB" to the "0xFFRRGGBB" string format BannerCarousel parses.
  String _hexToArgb(String hex) => '0xFF${hex.replaceFirst('#', '')}';

  /// Converts the "0xFFRRGGBB" string format back to "#RRGGBB" for editing.
  String argbToHex(String argb) => '#${argb.replaceFirst('0xFF', '')}';

  Future<void> createBanner({
    required String title,
    required String description,
    required String gradientStartHex,
    required String gradientEndHex,
    int sortOrder = 0,
  }) async {
    await ApiClient.post('/banners', body: {
      'title': title,
      'description': description,
      'gradient_start_hex': gradientStartHex,
      'gradient_end_hex': gradientEndHex,
      'sort_order': sortOrder,
    });
  }

  Future<void> updateBanner(
    String id, {
    required String title,
    required String description,
    required String gradientStartHex,
    required String gradientEndHex,
  }) async {
    await ApiClient.patch('/banners/$id', body: {
      'title': title,
      'description': description,
      'gradient_start_hex': gradientStartHex,
      'gradient_end_hex': gradientEndHex,
    });
  }

  Future<void> deactivateBanner(String id) async {
    await ApiClient.patch('/banners/$id', body: {'is_active': false});
  }

  Future<List<NewsEvent>> fetchNewsEvents() async {
    final rows = (await ApiClient.get('/news-events')) as List;
    return rows
        .map((r) => NewsEvent(
              id: r['id'] as String,
              title: r['title'] as String,
              date: r['event_date'] as String,
              category: (r['category'] as String) == 'event' ? 'Event' : 'News',
              description: (r['description'] as String?) ?? '',
            ))
        .toList();
  }

  Future<List<CalendarEventItem>> fetchCalendarEvents() async {
    final rows = (await ApiClient.get('/calendar-events')) as List;
    return rows
        .map((r) => CalendarEventItem(
              id: r['id'] as String,
              date: DateTime.parse(r['event_date'] as String),
              title: r['title'] as String,
              type: _titleCase(r['type'] as String),
            ))
        .toList();
  }

  String _titleCase(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
