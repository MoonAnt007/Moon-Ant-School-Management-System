import 'package:flutter/material.dart';

/// Simplified three-bucket breakpoints (phone / tablet / desktop) used
/// throughout the app to keep layouts readable on larger screens instead of
/// just stretching phone-shaped content edge-to-edge.
class Breakpoints {
  Breakpoints._();
  static const double tablet = 600;
  static const double desktop = 1024;
}

enum ScreenSize { mobile, tablet, desktop }

extension ResponsiveContext on BuildContext {
  ScreenSize get screenSize {
    final width = MediaQuery.sizeOf(this).width;
    if (width >= Breakpoints.desktop) return ScreenSize.desktop;
    if (width >= Breakpoints.tablet) return ScreenSize.tablet;
    return ScreenSize.mobile;
  }

  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;
  bool get isWide => screenSize != ScreenSize.mobile;
}

/// Centers [child] and caps its width on tablet/desktop so lists, forms and
/// cards don't stretch edge-to-edge on large screens. A no-op on phones,
/// where [maxWidth] is wider than the available space anyway.
class ResponsiveCenter extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveCenter({super.key, required this.child, this.maxWidth = 720});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Column count for grid layouts (dashboard tiles, card grids), scaling with
/// available width instead of a fixed phone-sized count.
int responsiveGridColumns(
  BuildContext context, {
  int mobile = 3,
  int tablet = 4,
  int desktop = 6,
}) {
  return switch (context.screenSize) {
    ScreenSize.desktop => desktop,
    ScreenSize.tablet => tablet,
    ScreenSize.mobile => mobile,
  };
}

/// Shows a form bottom sheet capped to a comfortable reading width on
/// tablet/desktop instead of stretching full-bleed; unchanged on phones.
Future<T?> showResponsiveFormSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    constraints: const BoxConstraints(maxWidth: 480),
    builder: builder,
  );
}

/// Runs a form/dialog submit [action] (a Supabase insert/update/delete via a
/// provider method), closing [context]'s enclosing sheet only if it succeeds.
/// On failure the sheet stays open and the error is surfaced in a SnackBar —
/// without this, a rejected write (e.g. an RLS policy denial) looks identical
/// to a successful save because nothing else reports it.
/// Runs a pull-to-refresh [action] (a provider's `refresh()`/granular
/// `refreshX()` call), turning any failure into a friendly SnackBar instead
/// of letting it surface as a raw exception through RefreshIndicator. Never
/// clears existing data itself — each provider only overwrites a field after
/// its own fetch succeeds, so a failed refresh leaves stale data visible
/// rather than blanking the screen.
Future<void> runRefresh(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (e) {
    if (!context.mounted) return;
    final text = e.toString();
    final isNetworkError =
        text.contains('SocketException') ||
        text.toLowerCase().contains('failed host lookup');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isNetworkError
              ? 'No internet connection. Unable to refresh data.'
              : 'Unable to refresh data. Please check your connection and try again.',
        ),
      ),
    );
  }
}

Future<void> runFormSubmit(
  BuildContext context,
  Future<void> Function() action, {
  String? successMessage,
}) async {
  try {
    await action();
    if (context.mounted) {
      final messenger = successMessage != null
          ? ScaffoldMessenger.of(context)
          : null;
      Navigator.pop(context);
      if (messenger != null)
        messenger.showSnackBar(SnackBar(content: Text(successMessage!)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }
}
