import 'package:flutter/material.dart';
import '../core/responsive.dart';

/// Shared scaffold for all feature screens: yellow app bar with back arrow,
/// consistent title style, optional trailing actions. Body content is capped
/// to a comfortable reading width and centered on tablet/desktop so lists and
/// forms don't stretch edge-to-edge on large screens.
class FeatureScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget? bottomBar;
  final double maxContentWidth;

  const FeatureScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.bottomBar,
    this.maxContentWidth = 720,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: ResponsiveCenter(maxWidth: maxContentWidth, child: body),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: const Color(0xFFCCCCCC)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF9A9A9A), fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
