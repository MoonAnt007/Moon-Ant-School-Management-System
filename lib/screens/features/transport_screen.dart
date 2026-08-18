import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class TransportScreen extends StatelessWidget {
  const TransportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final info = data.transportInfo;

    if (info == null) {
      return FeatureScaffold(
        title: 'Transport',
        onRefresh: data.refresh,
        body: const RefreshableEmptyState(
          icon: Icons.directions_bus_outlined,
          message: 'No transport route assigned yet.',
        ),
      );
    }

    return FeatureScaffold(
      title: 'Transport',
      onRefresh: data.refresh,
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.tileTransport,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.directions_bus_filled,
                  color: AppColors.white,
                  size: 48,
                ),
                const SizedBox(height: 10),
                Text(
                  info.routeNo,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  info.vehicleNo,
                  style: const TextStyle(color: AppColors.white, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _row(Icons.person_outline, 'Driver', info.driverName),
                const Divider(height: 1),
                _row(Icons.call_outlined, 'Driver Contact', info.driverPhone),
                const Divider(height: 1),
                _row(
                  Icons.location_on_outlined,
                  'Pickup Point',
                  info.pickupPoint,
                ),
                const Divider(height: 1),
                _row(Icons.schedule_outlined, 'Pickup Time', info.pickupTime),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: AppColors.tileTransport),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    );
  }
}
