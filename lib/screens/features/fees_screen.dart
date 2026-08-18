import 'package:flutter/material.dart';
import '../../widgets/feature_scaffold.dart';

/// Fees is on hold for now — online payments and receipts aren't wired up to
/// a real payment gateway yet, so the screen stays a placeholder until that
/// work is scheduled rather than exposing pay/receipt actions that only fake
/// success.
class FeesScreen extends StatelessWidget {
  const FeesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeatureScaffold(
      title: 'Fees',
      body: EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        message: 'Fees management is coming soon.\n\nYou\'ll be able to view fee details, pay online, and download receipts here once this feature is ready.',
      ),
    );
  }
}
