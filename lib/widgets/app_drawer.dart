import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_constants.dart';
import '../models/app_models.dart';
import '../providers/app_data_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/super_admin_data_provider.dart';

class AppDrawer extends StatelessWidget {
  /// True when shown as a permanently-docked side panel (tablet/desktop)
  /// rather than a slide-in modal (phone) — changes tap handling, since
  /// there's no drawer overlay route to pop in the embedded case.
  final bool embedded;

  const AppDrawer({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    final content = SafeArea(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.brandYellow,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.white,
                  child: Icon(Icons.person, color: AppColors.brandYellowDark, size: 30),
                ),
                const SizedBox(height: 10),
                Text(
                  user?.name ?? 'Guest',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.ink),
                ),
                Text(
                  user?.email ?? '',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _go(context, AppRoutes.profile),
                  child: const Text(
                    'View Profile',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: switch (auth.role) {
                UserRole.teacher => _teacherItems(context),
                UserRole.admin => _adminItems(context),
                UserRole.parent => _parentItems(context),
                UserRole.superAdmin => _superAdminItems(context),
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              AppConstants.appName,
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.inkSoft),
            ),
          ),
        ],
      ),
    );

    if (embedded) {
      return Material(
        color: AppColors.white,
        elevation: 1,
        child: SizedBox(width: 280, child: content),
      );
    }
    return Drawer(child: content);
  }

  List<Widget> _parentItems(BuildContext context) {
    return [
      _tile(context, Icons.dashboard_outlined, 'Dashboard', AppRoutes.dashboard, replace: true),
      _tile(context, Icons.chat_bubble_outline, 'Chats', AppRoutes.chatList),
      _tile(context, Icons.bookmark_border, 'News & Events', AppRoutes.newsEvents),
      _tile(context, Icons.work_outline, 'Homework', AppRoutes.homework),
      _tile(context, Icons.fact_check_outlined, 'Exam Reports', AppRoutes.marks),
      _tile(context, Icons.watch_later_outlined, 'Time Table', AppRoutes.timetable),
      _tile(context, Icons.info_outline, 'Notifications', AppRoutes.notifications),
      const Divider(height: 24),
      _logoutTile(context),
    ];
  }

  List<Widget> _teacherItems(BuildContext context) {
    return [
      _tile(context, Icons.dashboard_outlined, 'Dashboard', AppRoutes.dashboard, replace: true),
      _tile(context, Icons.bookmark_border, 'News & Events', AppRoutes.newsEvents),
      _tile(context, Icons.work_outline, 'Homework', AppRoutes.homework),
      _tile(context, Icons.groups_outlined, 'Students', AppRoutes.students),
      _tile(context, Icons.check_circle_outline, 'Attendance', AppRoutes.attendance),
      _tile(context, Icons.swap_horiz_outlined, 'Substitute Duty', AppRoutes.substituteDuty),
      _tile(context, Icons.shield_outlined, 'Marks', AppRoutes.marks),
      _tile(context, Icons.warning_amber_outlined, 'Remark', AppRoutes.remark),
      _tile(context, Icons.info_outline, 'Notifications', AppRoutes.notifications),
      const Divider(height: 24),
      _logoutTile(context),
    ];
  }

  List<Widget> _adminItems(BuildContext context) {
    return [
      _tile(context, Icons.dashboard_outlined, 'Dashboard', AppRoutes.dashboard, replace: true),
      _tile(context, Icons.badge_outlined, 'Staff Management', AppRoutes.staff),
      _tile(context, Icons.groups_2_outlined, 'Class Incharge', AppRoutes.classIncharge),
      _tile(context, Icons.groups_outlined, 'Students', AppRoutes.students),
      _tile(context, Icons.event_busy_outlined, 'Teacher Absences', AppRoutes.substituteDuty),
      _tile(context, Icons.swap_horiz_outlined, 'Substitute Coverage', AppRoutes.substituteCoverage),
      _tile(context, Icons.bookmark_border, 'News & Events', AppRoutes.newsEvents),
      _tile(context, Icons.info_outline, 'Notifications', AppRoutes.notifications),
      const Divider(height: 24),
      _logoutTile(context),
    ];
  }

  // Platform-only: Dashboard, Schools, Admin Management, Admin Permissions,
  // Audit Logs, Platform Settings, Profile, Logout — deliberately no
  // Students/Parents/Staff/Attendance/Marks/Exams/Assignments/Fees/Classes/
  // Timetable entries (spec section 4). The backend also structurally
  // rejects those calls for a super_admin token — see denyPlatformAdmin.
  List<Widget> _superAdminItems(BuildContext context) {
    return [
      _tile(context, Icons.dashboard_outlined, 'Dashboard', AppRoutes.superAdminDashboard, replace: true),
      _tile(context, Icons.apartment_outlined, 'Schools', AppRoutes.schoolsManagement),
      _tile(context, Icons.admin_panel_settings_outlined, 'Admin Management', AppRoutes.adminManagement),
      _tile(context, Icons.lock_outline, 'Audit Logs', AppRoutes.platformAuditLog),
      _tile(context, Icons.settings_outlined, 'Platform Settings', AppRoutes.platformSettings),
      _tile(context, Icons.person_outline, 'Profile', AppRoutes.profile),
      const Divider(height: 24),
      _logoutTile(context),
    ];
  }

  Widget _tile(BuildContext context, IconData icon, String label, String route, {bool replace = false}) {
    return ListTile(
      leading: Icon(icon, color: AppColors.ink),
      title: Text(label, style: const TextStyle(color: AppColors.ink)),
      onTap: () => _go(context, route, replace: replace),
    );
  }

  /// Closes the drawer overlay first when it's modal (phone); on an embedded
  /// side panel there's no overlay route to close, so this would otherwise
  /// incorrectly pop the current page instead.
  void _go(BuildContext context, String route, {bool replace = false}) {
    if (!embedded) Navigator.pop(context);
    if (replace) {
      Navigator.pushReplacementNamed(context, route);
    } else {
      Navigator.pushNamed(context, route);
    }
  }

  Widget _logoutTile(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.power_settings_new, color: AppColors.danger),
      title: const Text('Logout', style: TextStyle(color: AppColors.danger)),
      onTap: () {
        final auth = context.read<AuthProvider>();
        final data = context.read<AppDataProvider>();
        final superAdminData = context.read<SuperAdminDataProvider>();
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (route) => false);
        auth.logout();
        data.reset();
        superAdminData.reset();
      },
    );
  }
}
