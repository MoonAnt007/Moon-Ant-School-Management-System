import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/platform_repository.dart';
import '../../providers/auth_provider.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/app_drawer.dart';

/// Platform-level dashboard for the Super Admin role: Schools + Admins +
/// recent platform activity only. Deliberately has no student/parent/staff/
/// attendance/marks/fees data anywhere on this screen or the sidebar it
/// sits inside — see AppDrawer's super-admin branch and the backend's
/// denyPlatformAdmin middleware, which would reject those calls anyway.
class SuperAdminDashboardScreen extends StatefulWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  State<SuperAdminDashboardScreen> createState() =>
      _SuperAdminDashboardScreenState();
}

class _SuperAdminDashboardScreenState extends State<SuperAdminDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final data = context.watch<SuperAdminDataProvider>();
    final isWide = context.isWide;

    final appBar = AppBar(
      title: const Text('Platform Dashboard'),
      automaticallyImplyLeading: !isWide,
      leading: isWide
          ? null
          : Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
    );

    final content = data.isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: () => runRefresh(context, data.refreshAll),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ResponsiveCenter(
                maxWidth: 1000,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome, ${auth.currentUser?.name ?? 'Super Admin'}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: responsiveGridColumns(
                          context,
                          mobile: 2,
                          tablet: 3,
                          desktop: 4,
                        ),
                        childAspectRatio: 1.5,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        children: [
                          _StatCard(
                            label: 'Total Schools',
                            value: data.totalSchools,
                            color: AppColors.tileSchools,
                            icon: Icons.apartment_outlined,
                          ),
                          _StatCard(
                            label: 'Active Schools',
                            value: data.activeSchools,
                            color: AppColors.success,
                            icon: Icons.check_circle_outline,
                          ),
                          _StatCard(
                            label: 'Inactive Schools',
                            value: data.inactiveSchools,
                            color: AppColors.inkSoft,
                            icon: Icons.pause_circle_outline,
                          ),
                          _StatCard(
                            label: 'Total Admins',
                            value: data.totalAdmins,
                            color: AppColors.tileAdmins,
                            icon: Icons.admin_panel_settings_outlined,
                          ),
                          _StatCard(
                            label: 'Active Admins',
                            value: data.activeAdmins,
                            color: AppColors.success,
                            icon: Icons.person_outline,
                          ),
                          _StatCard(
                            label: 'Suspended Admins',
                            value: data.suspendedAdmins,
                            color: AppColors.danger,
                            icon: Icons.block_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Recent Admin Activity',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ActivityList(
                        entries: data.recentAdminActivity,
                        emptyMessage: 'No recent admin activity.',
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Recent School Activity',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ActivityList(
                        entries: data.recentSchoolActivity,
                        emptyMessage: 'No recent school activity.',
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          );

    if (isWide) {
      return Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppDrawer(embedded: true),
            Expanded(
              child: Scaffold(appBar: appBar, body: content),
            ),
          ],
        ),
      );
    }

    return Scaffold(appBar: appBar, drawer: const AppDrawer(), body: content);
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.ink,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  final List<PlatformAuditEntry> entries;
  final String emptyMessage;

  const _ActivityList({required this.entries, required this.emptyMessage});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.fieldBorder),
        ),
        child: Text(
          emptyMessage,
          style: const TextStyle(color: AppColors.inkSoft),
        ),
      );
    }
    return Column(
      children: entries.map((e) {
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.fieldBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.action.replaceAll('_', ' ').replaceAll('.', ' '),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (e.targetLabel != null)
                      Text(
                        e.targetLabel!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '${e.createdAt.hour.toString().padLeft(2, '0')}:${e.createdAt.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
