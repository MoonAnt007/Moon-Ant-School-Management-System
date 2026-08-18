import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/platform_repository.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Sidebar entry point (spec section 4): picks which Admin to configure,
/// then hands off to [AdminPermissionsEditor]. Reached with no arguments
/// from the drawer, or directly with an id from Admin Management's
/// "Permissions" action.
class AdminPermissionsScreen extends StatelessWidget {
  final String? adminId;

  const AdminPermissionsScreen({super.key, this.adminId});

  @override
  Widget build(BuildContext context) {
    if (adminId != null) return AdminPermissionsEditor(adminId: adminId!);

    final data = context.watch<SuperAdminDataProvider>();
    return FeatureScaffold(
      title: 'Admin Permissions',
      maxContentWidth: 720,
      onRefresh: data.refreshAdmins,
      body: data.admins.isEmpty
          ? const RefreshableEmptyState(
              icon: Icons.lock_outline,
              message: 'No admins to configure yet.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: data.admins.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final a = data.admins[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      a.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(a.schoolName),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminPermissionsEditor(adminId: a.id),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Configures what one Admin is allowed to do (spec section 7), grouped
/// exactly as School/Staff/Student/Parent/Academic/Attendance/Fees/Reports.
/// The Super Admin only ever *sets* these flags here — it never opens the
/// Student/Staff/etc. screens itself.
class AdminPermissionsEditor extends StatefulWidget {
  final String adminId;

  const AdminPermissionsEditor({super.key, required this.adminId});

  @override
  State<AdminPermissionsEditor> createState() => _AdminPermissionsEditorState();
}

class _AdminPermissionsEditorState extends State<AdminPermissionsEditor> {
  late Map<String, bool> _values;
  bool _initialized = false;

  void _ensureInitialized(PlatformAdminRow admin) {
    if (_initialized) return;
    _values = {
      for (final keys in kAdminPermissionGroups.values)
        for (final key in keys) key: (admin.permissions?[key] as bool?) ?? true,
    };
    _initialized = true;
  }

  static String _labelFor(String key) {
    final part = key.split('.').last;
    final withSpaces = part.replaceAllMapped(
      RegExp('([a-z])([A-Z])'),
      (m) => '${m[1]} ${m[2]}',
    );
    return withSpaces[0].toUpperCase() + withSpaces.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<SuperAdminDataProvider>();
    final matches = data.admins.where((a) => a.id == widget.adminId);
    final admin = matches.isEmpty ? null : matches.first;

    if (admin == null) {
      return const FeatureScaffold(
        title: 'Admin Permissions',
        body: EmptyState(icon: Icons.lock_outline, message: 'Admin not found.'),
      );
    }
    _ensureInitialized(admin);

    return FeatureScaffold(
      title: 'Permissions · ${admin.name}',
      maxContentWidth: 720,
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final group in kAdminPermissionGroups.entries) ...[
            Text(
              group.key,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.ink,
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (final key in group.value)
                    SwitchListTile(
                      value: _values[key] ?? true,
                      onChanged: (v) => setState(() => _values[key] = v),
                      title: Text(_labelFor(key)),
                      activeThumbColor: AppColors.tilePermissions,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await runFormSubmit(
                      context,
                      () => data.setAdminPermissions(admin.id, null),
                    );
                    setState(() => _initialized = false);
                  },
                  child: const Text('Grant All (Reset)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => runFormSubmit(
                    context,
                    () => data.setAdminPermissions(admin.id, Map.of(_values)),
                  ),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
