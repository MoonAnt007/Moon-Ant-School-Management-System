import 'package:intl/intl.dart';
import '../../core/api_client.dart';
import '../../models/app_models.dart';

class ChatRepository {
  String _roleLabel(String? role) => switch (role) {
        'teacher' => 'Teacher',
        'admin' => 'Admin',
        _ => 'Parent',
      };

  String _formatTime(String createdAt) {
    final dt = DateTime.parse(createdAt).toLocal();
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = dt.year == yesterday.year && dt.month == yesterday.month && dt.day == yesterday.day;
    if (isToday) return DateFormat('h:mm a').format(dt);
    if (isYesterday) return 'Yesterday';
    return DateFormat('d MMM').format(dt);
  }

  Future<List<ChatThread>> fetchThreads(String myProfileId) async {
    final rows = (await ApiClient.get('/chat/threads')) as List;
    return rows.map((row) {
      final other = row['other_profile'] as Map<String, dynamic>?;
      final messages = (row['messages'] as List).map((m) => ChatMessage(
            id: m['id'] as String,
            text: m['body'] as String,
            isMe: m['sender_id'] == myProfileId,
            time: _formatTime(m['created_at'] as String),
          ));
      return ChatThread(
        id: row['id'] as String,
        name: (other?['name'] as String?) ?? 'Unknown',
        role: _roleLabel(other?['role'] as String?),
        messages: messages.toList(),
      );
    }).toList();
  }

  Future<ChatMessage> sendMessage(String threadId, String senderId, String text) async {
    final row = await ApiClient.post('/chat/threads/$threadId/messages', body: {'body': text});
    return ChatMessage(id: row['id'] as String, text: text, isMe: true, time: 'Now');
  }
}
