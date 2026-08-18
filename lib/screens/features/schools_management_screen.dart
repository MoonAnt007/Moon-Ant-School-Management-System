import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/platform_repository.dart';
import '../../providers/super_admin_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Super-Admin-only. Deliberately shows only school-level fields (section 5)
/// — never that school's students/parents/staff.
class SchoolsManagementScreen extends StatefulWidget {
  const SchoolsManagementScreen({super.key});

  @override
  State<SchoolsManagementScreen> createState() =>
      _SchoolsManagementScreenState();
}

class _SchoolsManagementScreenState extends State<SchoolsManagementScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = context.watch<SuperAdminDataProvider>();
    final schools = data.schools
        .where((s) => s.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return FeatureScaffold(
      title: 'Schools',
      maxContentWidth: 900,
      onRefresh: data.refreshSchools,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.tileSchools,
        onPressed: () => _showSchoolForm(context, data),
        child: const Icon(Icons.add_business_outlined, color: AppColors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search schools...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: schools.isEmpty
                ? const RefreshableEmptyState(
                    icon: Icons.apartment_outlined,
                    message: 'No schools found.',
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: schools.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = schools[i];
                      return Card(
                        child: ListTile(
                          onTap: () =>
                              _showSchoolForm(context, data, existing: s),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.tileSchools,
                            child: Text(
                              s.name.isNotEmpty ? s.name.substring(0, 1) : '?',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            s.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${s.adminCount} admin(s) · ${s.city ?? 'No city set'}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) =>
                                _handleAction(context, data, s, action),
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              if (s.status != 'active')
                                const PopupMenuItem(
                                  value: 'activate',
                                  child: Text('Activate'),
                                ),
                              if (s.status != 'inactive')
                                const PopupMenuItem(
                                  value: 'deactivate',
                                  child: Text('Deactivate'),
                                ),
                              if (s.status != 'suspended')
                                const PopupMenuItem(
                                  value: 'suspend',
                                  child: Text('Suspend'),
                                ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _statusColor(
                                  s.status,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                s.status,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _statusColor(s.status),
                                ),
                              ),
                            ),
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
    PlatformSchool s,
    String action,
  ) async {
    switch (action) {
      case 'edit':
        _showSchoolForm(context, data, existing: s);
        return;
      case 'activate':
        await runFormSubmit(
          context,
          () => data.setSchoolStatus(s.id, 'active'),
        );
        return;
      case 'deactivate':
        await runFormSubmit(
          context,
          () => data.setSchoolStatus(s.id, 'inactive'),
        );
        return;
      case 'suspend':
        await runFormSubmit(
          context,
          () => data.setSchoolStatus(s.id, 'suspended'),
        );
        return;
    }
  }

  void _showSchoolForm(
    BuildContext context,
    SuperAdminDataProvider data, {
    PlatformSchool? existing,
  }) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final codeController = TextEditingController(text: existing?.code ?? '');
    final emailController = TextEditingController(text: existing?.email ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final addressController = TextEditingController(
      text: existing?.address ?? '',
    );
    final cityController = TextEditingController(text: existing?.city ?? '');
    final stateController = TextEditingController(text: existing?.state ?? '');
    final countryController = TextEditingController(
      text: existing?.country ?? '',
    );
    final websiteController = TextEditingController(
      text: existing?.website ?? '',
    );
    final logoController = TextEditingController(text: existing?.logoUrl ?? '');
    final academicYearController = TextEditingController(
      text: existing?.academicYear ?? '',
    );

    showResponsiveFormSheet(
      context: context,
      builder: (context) => Padding(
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
                existing == null ? 'Create School' : 'Edit School',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(hintText: 'School name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeController,
                decoration: const InputDecoration(hintText: 'School code'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailController,
                decoration: const InputDecoration(hintText: 'School email'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: 'Phone number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(hintText: 'Address'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: cityController,
                      decoration: const InputDecoration(hintText: 'City'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: stateController,
                      decoration: const InputDecoration(hintText: 'State'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: countryController,
                decoration: const InputDecoration(hintText: 'Country'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: websiteController,
                decoration: const InputDecoration(hintText: 'Website'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: logoController,
                decoration: const InputDecoration(hintText: 'Logo URL'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: academicYearController,
                decoration: const InputDecoration(
                  hintText: 'Academic year (e.g. 2026-27)',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (nameController.text.trim().isEmpty) return;
                    final fields = {
                      'name': nameController.text.trim(),
                      'code': codeController.text.trim().isEmpty
                          ? null
                          : codeController.text.trim(),
                      'email': emailController.text.trim().isEmpty
                          ? null
                          : emailController.text.trim(),
                      'phone': phoneController.text.trim().isEmpty
                          ? null
                          : phoneController.text.trim(),
                      'address': addressController.text.trim().isEmpty
                          ? null
                          : addressController.text.trim(),
                      'city': cityController.text.trim().isEmpty
                          ? null
                          : cityController.text.trim(),
                      'state': stateController.text.trim().isEmpty
                          ? null
                          : stateController.text.trim(),
                      'country': countryController.text.trim().isEmpty
                          ? null
                          : countryController.text.trim(),
                      'website': websiteController.text.trim().isEmpty
                          ? null
                          : websiteController.text.trim(),
                      'logo_url': logoController.text.trim().isEmpty
                          ? null
                          : logoController.text.trim(),
                      'academic_year':
                          academicYearController.text.trim().isEmpty
                          ? null
                          : academicYearController.text.trim(),
                    };
                    runFormSubmit(
                      context,
                      () => existing == null
                          ? data.createSchool(fields)
                          : data.updateSchool(existing.id, fields),
                    );
                  },
                  child: Text(existing == null ? 'Create' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
