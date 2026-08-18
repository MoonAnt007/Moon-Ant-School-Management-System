import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/logo_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _schoolController = TextEditingController(text: 'Moon Ant School');
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _schoolController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_phoneController.text.trim().isEmpty || _passwordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter phone number and password')),
      );
      return;
    }
    setState(() => _isLoading = true);
    final authProvider = context.read<AuthProvider>();
    var success = await authProvider.login(
      schoolName: _schoolController.text,
      phone: _phoneController.text,
      password: _passwordController.text,
    );
    final isSuperAdmin = authProvider.role == UserRole.superAdmin;
    String? loadError;
    if (success && mounted) {
      try {
        if (isSuperAdmin) {
          await context.read<SuperAdminDataProvider>().initialize();
        } else {
          await context.read<AppDataProvider>().initialize();
        }
      } catch (e) {
        success = false;
        loadError = 'Signed in, but could not load your data: $e';
      }
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (success) {
      Navigator.pushReplacementNamed(context, isSuperAdmin ? AppRoutes.superAdminDashboard : AppRoutes.dashboard);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loadError ?? authProvider.lastLoginError ?? 'Login failed. Please check your details.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Single-column layout for every screen size: form on top, yellow
    // brand band along the bottom. On phones the form area scrolls so it
    // still fits once the on-screen keyboard opens; on laptop/desktop
    // there's always enough height, so it's just centered with no scroll.
    final formSection = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          const LogoBadge(size: 104),
          const SizedBox(height: 34),
          _buildForm(),
        ],
      ),
    );

    final isWide = context.isWide;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              // Phones split 58/42 with the brand band; laptop/desktop give
              // the brand band a small fixed height instead so the form
              // always has enough room to fit without scrolling.
              flex: isWide ? 1 : 58,
              child: Center(
                child: isWide
                    ? formSection
                    : SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
                        child: formSection,
                      ),
              ),
            ),
            if (isWide)
              SizedBox(height: 140, child: _brandPanel(compact: true))
            else
              Expanded(flex: 42, child: _brandPanel(compact: true)),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      children: [
        TextField(
          controller: _schoolController,
          style: const TextStyle(fontWeight: FontWeight.w600),
          decoration: const InputDecoration(
            hintText: 'Enter school name',
            suffixIcon: Icon(Icons.edit_outlined, size: 20, color: AppColors.inkSoft),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          style: const TextStyle(fontWeight: FontWeight.w600),
          decoration: const InputDecoration(hintText: 'Phone No.'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          style: const TextStyle(fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: 'Password',
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: AppColors.inkSoft,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.pushNamed(context, AppRoutes.support),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.headset_mic_outlined, size: 18, color: AppColors.ink),
                  SizedBox(width: 4),
                  Text('Support', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleLogin,
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.white),
                  )
                : const Text('Login'),
          ),
        ),
      ],
    );
  }

  Widget _brandPanel({required bool compact}) {
    return Container(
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
        padding: EdgeInsets.only(bottom: compact ? 22 : 0),
        child: Column(
          mainAxisAlignment: compact ? MainAxisAlignment.end : MainAxisAlignment.center,
          children: [
            LogoBadge(size: compact ? 40 : 96, showLabel: false),
            const SizedBox(height: 8),
            Text(
              AppConstants.appName,
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink, fontSize: compact ? 15 : 26),
            ),
            const SizedBox(height: 2),
            Text(
              AppConstants.appVersion,
              style: TextStyle(fontSize: compact ? 11 : 13, color: AppColors.ink.withValues(alpha: 0.65)),
            ),
          ],
        ),
      ),
    );
  }
}
