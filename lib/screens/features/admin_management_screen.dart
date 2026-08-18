import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/platform_repository.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/feature_scaffold.dart';
import 'admin_permissions_screen.dart';

/// Super-Admin-only Admin Management (spec section 6): Admin | Email |
/// School | Status | Last Login | Created | Actions. Never shows the
/// school's students/parents — only the Admin account rows themselves.
class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key});

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<SuperAdminDataProvider>();
    final admins = data.admins
        .where((a) => a.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return FeatureScaffold(
      title: 'Admin Management',
      maxContentWidth: 900,
      onRefresh: data.refreshAdmins,
      floatingActionButton: data.schools.isEmpty
          ? null
          : FloatingActionButton(
              backgroundColor: AppColors.tileAdmins,
              onPressed: () => _showAdminForm(context, data),
              child: const Icon(
                Icons.person_add_alt_1_outlined,
                color: AppColors.white,
              ),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search admins...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: admins.isEmpty
                ? const RefreshableEmptyState(
                    icon: Icons.admin_panel_settings_outlined,
                    message: 'No admins found.',
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: admins.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final a = admins[i];
                      return Card(
                        child: ListTile(
                          onTap: () =>
                              _showAdminForm(context, data, existing: a),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.tileAdmins,
                            child: Text(
                              a.name.isNotEmpty ? a.name.substring(0, 1) : '?',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            a.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${a.email ?? a.phone} · ${a.schoolName}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusColor(
                                    a.status,
                                  ).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  a.status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: _statusColor(a.status),
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) =>
                                    _handleAction(context, data, a, action),
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'view',
                                    child: Text('View'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'permissions',
                                    child: Text('Permissions'),
                                  ),
                                  if (a.status != 'active')
                                    const PopupMenuItem(
                                      value: 'activate',
                                      child: Text('Activate'),
                                    ),
                                  if (a.status == 'active')
                                    const PopupMenuItem(
                                      value: 'deactivate',
                                      child: Text('Deactivate'),
                                    ),
                                  if (a.status != 'suspended')
                                    const PopupMenuItem(
                                      value: 'suspend',
                                      child: Text('Suspend'),
                                    ),
                                  if (a.status == 'suspended')
                                    const PopupMenuItem(
                                      value: 'reactivate',
                                      child: Text('Reactivate'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'reset_password',
                                    child: Text('Reset Password'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) => switch (status) {
    'active' => AppColors.success,
    'suspended' => AppColors.danger,
    _ => AppColors.inkSoft,
  };

  Future<void> _handleAction(
    BuildContext context,
    SuperAdminDataProvider data,
    PlatformAdminRow a,
    String action,
  ) async {
    switch (action) {
      case 'view':
      case 'edit':
        _showAdminForm(context, data, existing: a);
        return;
      case 'permissions':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminPermissionsEditor(adminId: a.id),
          ),
        );
        return;
      case 'activate':
        await runFormSubmit(context, () => data.setAdminStatus(a.id, 'active'));
        return;
      case 'deactivate':
        await runFormSubmit(
          context,
          () => data.setAdminStatus(a.id, 'inactive'),
        );
        return;
      case 'suspend':
        await runFormSubmit(
          context,
          () => data.setAdminStatus(a.id, 'suspended'),
        );
        return;
      case 'reactivate':
        await runFormSubmit(context, () => data.setAdminStatus(a.id, 'active'));
        return;
      case 'reset_password':
        _showResetPasswordDialog(context, data, a);
        return;
      case 'delete':
        _confirmDelete(context, data, a);
        return;
    }
  }

  void _confirmDelete(
    BuildContext context,
    SuperAdminDataProvider data,
    PlatformAdminRow a,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete admin?'),
        content: Text(
          'This permanently removes ${a.name}\'s admin account. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              runFormSubmit(context, () => data.deleteAdmin(a.id));
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }

  void _showResetPasswordDialog(
    BuildContext context,
    SuperAdminDataProvider data,
    PlatformAdminRow a,
  ) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset password for ${a.name}'),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: const InputDecoration(
            hintText: 'New password (min 6 characters)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.trim().length < 6) return;
              Navigator.pop(context);
              runFormSubmit(
                context,
                () => data.resetAdminPassword(a.id, controller.text.trim()),
              );
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  void _showAdminForm(
    BuildContext context,
    SuperAdminDataProvider data, {
    PlatformAdminRow? existing,
  }) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final emailController = TextEditingController(text: existing?.email ?? '');
    final passwordController = TextEditingController();
    String? selectedSchoolId =
        existing?.schoolId ??
        (data.schools.isNotEmpty ? data.schools.first.id : null);

    showResponsiveFormSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Create Admin' : 'Edit Admin',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(hintText: 'Full name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  decoration: const InputDecoration(hintText: 'Email'),
                ),
                const SizedBox(height: 10),
                if (existing == null) ...[
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: 'Password (min 6 characters)',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  initialValue: selectedSchoolId,
                  decoration: const InputDecoration(hintText: 'School'),
                  items: data.schools
                      .map(
                        (s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.name)),
                      )
                      .toList(),
                  onChanged: (v) => setSheetState(() => selectedSchoolId = v),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (nameController.text.trim().isEmpty ||
                          phoneController.text.trim().isEmpty ||
                          selectedSchoolId == null)
                        return;
                      if (existing == null) {
                        if (passwordController.text.trim().length < 6) return;
                        await runFormSubmit(
                          context,
                          () => data.createAdmin(
                            name: nameController.text.trim(),
                            phone: phoneController.text.trim(),
                            password: passwordController.text.trim(),
                            schoolId: selectedSchoolId!,
                            contactEmail: emailController.text.trim().isEmpty
                                ? null
                                : emailController.text.trim(),
                          ),
                        );
                      } else {
                        final fields = {
                          'name': nameController.text.trim(),
                          'phone': phoneController.text.trim(),
                          'contact_email': emailController.text.trim().isEmpty
                              ? null
                              : emailController.text.trim(),
                        };
                        await runFormSubmit(
                          context,
                          () => data.updateAdmin(existing.id, fields),
                        );
                        if (selectedSchoolId != existing.schoolId &&
                            context.mounted) {
                          await data.reassignAdminSchool(
                            existing.id,
                            selectedSchoolId!,
                          );
                        }
                      }
                    },
                    child: Text(existing == null ? 'Create' : 'Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
