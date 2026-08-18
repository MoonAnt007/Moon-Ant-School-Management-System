import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';

class ChatScreen extends StatefulWidget {
  final ChatThread thread;

  const ChatScreen({super.key, required this.thread});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(widget.thread.name)),
      body: ResponsiveCenter(child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: widget.thread.messages.length,
              itemBuilder: (context, i) {
                final msg = widget.thread.messages[i];
                return Align(
                  alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72 > 420 ? 420 : MediaQuery.sizeOf(context).width * 0.72),
                    decoration: BoxDecoration(
                      color: msg.isMe ? AppColors.brandYellow : AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: msg.isMe ? null : Border.all(color: AppColors.fieldBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(msg.text),
                        const SizedBox(height: 4),
                        Text(msg.time, style: const TextStyle(fontSize: 10, color: AppColors.inkSoft)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(hintText: 'Type a message...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: AppColors.brandYellow),
                    icon: const Icon(Icons.send, color: AppColors.ink),
                    onPressed: () {
                      final text = _controller.text.trim();
                      if (text.isEmpty) return;
                      data.sendChatMessage(widget.thread, text);
                      _controller.clear();
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      )),
    );
  }
}
