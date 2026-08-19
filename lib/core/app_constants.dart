import 'package:flutter/material.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'Moon Ant';
  static const String appFullName = 'Moon Ant School Management App';
  static const String appVersion = 'version 1.0.0';

  static const String supportEmail = 'support@moonant.in';
  static const String supportPhone = '+91 98765 43210';
  static const String supportWebsite = 'https://moonant.app/help';
}

/// Describes one tile in the dashboard feature grid.
class DashboardTileConfig {
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  final int badge;

  const DashboardTileConfig({
    required this.label,
    required this.icon,
    required this.color,
    required this.route,
    this.badge = 0,
  });
}

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String support = '/support';
  static const String dashboard = '/dashboard';
  static const String profile = '/profile';

  static const String notifications = '/notifications';
  static const String leave = '/leave';
  static const String newsEvents = '/news-events';
  static const String chatList = '/chat';
  static const String homework = '/homework';
  static const String timetable = '/timetable';
  static const String marks = '/marks';
  static const String calendar = '/calendar';
  static const String fees = '/fees';
  static const String transport = '/transport';
  static const String onlineTest = '/online-test';

  static const String attendance = '/attendance';
  static const String students = '/students';
  static const String remark = '/remark';
  static const String substituteDuty = '/substitute-duty';

  static const String staff = '/staff';
  static const String classIncharge = '/class-incharge';
  static const String banners = '/banners';
  static const String substituteCoverage = '/substitute-coverage';

  // Super Admin (platform-level) only.
  static const String superAdminDashboard = '/super-admin/dashboard';
  static const String schoolsManagement = '/super-admin/schools';
  static const String adminManagement = '/super-admin/admins';
  static const String adminPermissions = '/super-admin/admin-permissions';
  static const String platformAuditLog = '/super-admin/audit-logs';
  static const String platformSettings = '/super-admin/settings';
}
