import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/logo_badge.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final minDelay = Future<void>.delayed(const Duration(milliseconds: 1200));
    var restored = await context.read<AuthProvider>().restoreSession();
    final isSuperAdmin = context.read<AuthProvider>().role == UserRole.superAdmin;
    if (restored && mounted) {
      try {
        if (isSuperAdmin) {
          await context.read<SuperAdminDataProvider>().initialize();
        } else {
          await context.read<AppDataProvider>().initialize();
        }
      } catch (_) {
        restored = false;
        await context.read<AuthProvider>().logout();
      }
    }
    await minDelay;
    if (!mounted) return;
    Navigator.pushReplacementNamed(
      context,
      !restored
          ? AppRoutes.login
          : isSuperAdmin
              ? AppRoutes.superAdminDashboard
              : AppRoutes.dashboard,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.white, AppColors.brandYellowPale, AppColors.brandYellow],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.6, 1.0],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const LogoBadge(size: 130),
              const SizedBox(height: 18),
              Text(
                AppConstants.appFullName,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppColors.inkSoft, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 28),
              const SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.brandYellowDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
