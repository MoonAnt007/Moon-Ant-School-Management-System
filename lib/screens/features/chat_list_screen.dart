import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final threads = data.chatThreads;

    return FeatureScaffold(
      title: 'Chats',
      onRefresh: data.refresh,
      body: threads.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.chat_bubble_outline,
              message: 'No conversations yet.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: threads.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final thread = threads[i];
                final last = thread.lastMessage;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.tileChat,
                    child: Text(
                      thread.name.substring(0, 1),
                      style: const TextStyle(color: AppColors.white),
                    ),
                  ),
                  title: Text(
                    thread.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    last?.text ?? 'No messages yet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    last?.time ?? '',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(thread: thread),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
