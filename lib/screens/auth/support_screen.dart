import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/responsive.dart';
import '../../widgets/logo_badge.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              flex: 58,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
                child: ResponsiveCenter(
                  maxWidth: 480,
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      const LogoBadge(size: 104),
                      const SizedBox(height: 34),
                      const Text('Support', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 28),
                      _infoLine(Icons.email_outlined, 'Email', AppConstants.supportEmail),
                      const SizedBox(height: 20),
                      _infoLine(Icons.call_outlined, 'Phone', AppConstants.supportPhone),
                      const SizedBox(height: 20),
                      _infoLine(Icons.public_outlined, 'Website', AppConstants.supportWebsite),
                      const SizedBox(height: 36),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Back to Login',
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 42,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.brandYellowPale, AppColors.brandYellow, AppColors.brandYellowDark],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 22),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const LogoBadge(size: 40, showLabel: false),
                      const SizedBox(height: 8),
                      const Text(AppConstants.appName, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink, fontSize: 15)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String label, String value) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppColors.brandYellowDark),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkSoft, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 4),
        Text(value, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink)),
      ],
    );
  }
}
