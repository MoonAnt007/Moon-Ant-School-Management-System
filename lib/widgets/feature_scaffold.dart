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

  /// When set, wraps [body] in a [RefreshIndicator] that calls this on
  /// pull-down, via [runRefresh] so a failed refresh shows a friendly
  /// SnackBar instead of crashing. [body]'s own scrollable (ListView/
  /// GridView/CustomScrollView) still needs `physics: const
  /// AlwaysScrollableScrollPhysics()` so the gesture registers reliably even
  /// with few items — see [RefreshableEmptyState] for the empty-list case.
  final Future<void> Function()? onRefresh;

  const FeatureScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.bottomBar,
    this.maxContentWidth = 720,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final content = ResponsiveCenter(maxWidth: maxContentWidth, child: body);
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: onRefresh == null
          ? content
          : RefreshIndicator(
              onRefresh: () => runRefresh(context, onRefresh!),
              child: content,
            ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
    );
  }
}

/// [EmptyState] wrapped in a minimal always-scrollable list, so a
/// pull-to-refresh gesture still registers when there's nothing to show yet
/// — a bare [EmptyState] has no Scrollable descendant for RefreshIndicator
/// to listen to. Use this instead of [EmptyState] for the empty-list branch
/// of any screen that sets [FeatureScaffold.onRefresh].
class RefreshableEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const RefreshableEmptyState({
    super.key,
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [EmptyState(icon: icon, message: message)],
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
