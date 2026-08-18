import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/feature_scaffold.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    return FeatureScaffold(
      title: 'Profile',
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(radius: 44, backgroundColor: AppColors.brandYellowPale, child: Icon(Icons.person, size: 48, color: AppColors.ink)),
          const SizedBox(height: 16),
          Center(child: Text(user?.name ?? '-', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          Center(child: Text(user?.designation ?? '-', style: const TextStyle(color: AppColors.inkSoft))),
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                ListTile(leading: const Icon(Icons.email_outlined), title: const Text('Email'), subtitle: Text(user?.email ?? '-')),
                const Divider(height: 1),
                ListTile(leading: const Icon(Icons.phone_outlined), title: const Text('Phone'), subtitle: Text(user?.phone ?? '-')),
                const Divider(height: 1),
                ListTile(leading: const Icon(Icons.badge_outlined), title: const Text('Role'), subtitle: Text(user?.role.name ?? '-')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
