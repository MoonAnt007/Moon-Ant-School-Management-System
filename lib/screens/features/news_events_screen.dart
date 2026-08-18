import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class NewsEventsScreen extends StatelessWidget {
  const NewsEventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final items = data.newsEvents;

    return FeatureScaffold(
      title: 'News & Events',
      onRefresh: data.refresh,
      body: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final item = items[i];
          final isEvent = item.category == 'Event';
          return Card(
            child: ListTile(
              onTap: () => _showDetail(context, item),
              leading: CircleAvatar(
                backgroundColor: isEvent
                    ? AppColors.tileNewsEvents
                    : AppColors.tileTimetable,
                child: Icon(
                  isEvent ? Icons.event_outlined : Icons.article_outlined,
                  color: AppColors.white,
                  size: 20,
                ),
              ),
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('${item.category} • ${item.date}'),
            ),
          );
        },
      ),
    );
  }

  void _showDetail(BuildContext context, NewsEvent item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.title),
        content: Text(item.description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
