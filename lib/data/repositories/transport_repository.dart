import '../../core/api_client.dart';
import '../../models/app_models.dart';

class TransportRepository {
  /// Returns null if this student has no transport route assigned — unlike
  /// the old mock (a single record shared by the whole school), a real
  /// backend has to represent "not on the bus" as a real, distinct state.
  Future<TransportInfo?> fetchTransportFor(String studentId) async {
    final assignment = await ApiClient.get('/student-transport', query: {'student_id': studentId});
    if (assignment == null) return null;

    final route = await ApiClient.get('/transport-routes/${assignment['route_id']}');

    return TransportInfo(
      routeNo: route['route_no'] as String,
      vehicleNo: (route['vehicle_no'] as String?) ?? '',
      driverName: (route['driver_name'] as String?) ?? '',
      driverPhone: (route['driver_phone'] as String?) ?? '',
      pickupPoint: (assignment['pickup_point'] as String?) ?? '',
      pickupTime: _formatTime(assignment['pickup_time'] as String?),
    );
  }

  String _formatTime(String? time) {
    if (time == null || time.isEmpty) return '';
    final parts = time.split(':');
    if (parts.length < 2) return time;
    final hour24 = int.tryParse(parts[0]) ?? 0;
    final minute = parts[1];
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:$minute $period';
  }
}
