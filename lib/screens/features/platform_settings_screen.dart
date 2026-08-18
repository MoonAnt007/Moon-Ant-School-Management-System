import 'package:flutter/material.dart';
import '../../core/responsive.dart';
import '../../data/repositories/platform_repository.dart';
import '../../widgets/feature_scaffold.dart';

/// Super-Admin-only. A small fixed set of platform-wide settings, backed by
/// a generic key-value table on the backend (PlatformSetting) so more
/// settings can be added later without another migration.
class PlatformSettingsScreen extends StatefulWidget {
  const PlatformSettingsScreen({super.key});

  @override
  State<PlatformSettingsScreen> createState() => _PlatformSettingsScreenState();
}

class _PlatformSettingsScreenState extends State<PlatformSettingsScreen> {
  final _repo = PlatformRepository();
  final _platformNameController = TextEditingController();
  final _supportEmailController = TextEditingController();
  bool _maintenanceMode = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await _repo.fetchSettings();
    _platformNameController.text = (settings['platform_name'] as String?) ?? '';
    _supportEmailController.text = (settings['support_email'] as String?) ?? '';
    _maintenanceMode = (settings['maintenance_mode'] as bool?) ?? false;
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _platformNameController.dispose();
    _supportEmailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await runFormSubmit(context, () async {
      await _repo.updateSettings({
        'platform_name': _platformNameController.text.trim(),
        'support_email': _supportEmailController.text.trim(),
        'maintenance_mode': _maintenanceMode,
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return FeatureScaffold(
      title: 'Platform Settings',
      maxContentWidth: 600,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(controller: _platformNameController, decoration: const InputDecoration(hintText: 'Platform name')),
                const SizedBox(height: 12),
                TextField(controller: _supportEmailController, decoration: const InputDecoration(hintText: 'Support email')),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _maintenanceMode,
                  onChanged: (v) => setState(() => _maintenanceMode = v),
                  title: const Text('Maintenance mode'),
                  subtitle: const Text('Reserved for a future maintenance banner.'),
                ),
                const SizedBox(height: 16),
                SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _save, child: const Text('Save'))),
              ],
            ),
    );
  }
}
