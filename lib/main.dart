import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api_client.dart';
import 'core/api_config.dart';
import 'core/app_constants.dart';
import 'core/app_theme.dart';
import 'providers/app_data_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/super_admin_data_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/support_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/dashboard/super_admin_dashboard_screen.dart';
import 'screens/features/admin_management_screen.dart';
import 'screens/features/admin_permissions_screen.dart';
import 'screens/features/attendance_screen.dart';
import 'screens/features/banner_management_screen.dart';
import 'screens/features/calendar_screen.dart';
import 'screens/features/chat_list_screen.dart';
import 'screens/features/class_incharge_screen.dart';
import 'screens/features/fees_screen.dart';
import 'screens/features/homework_screen.dart';
import 'screens/features/leave_screen.dart';
import 'screens/features/marks_screen.dart';
import 'screens/features/news_events_screen.dart';
import 'screens/features/notifications_screen.dart';
import 'screens/features/online_test_screen.dart';
import 'screens/features/platform_audit_log_screen.dart';
import 'screens/features/platform_settings_screen.dart';
import 'screens/features/profile_screen.dart';
import 'screens/features/remark_screen.dart';
import 'screens/features/schools_management_screen.dart';
import 'screens/features/staff_management_screen.dart';
import 'screens/features/students_screen.dart';
import 'screens/features/substitute_coverage_screen.dart';
import 'screens/features/teacher_absence_screen.dart';
import 'screens/features/timetable_screen.dart';
import 'screens/features/transport_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!ApiConfig.isConfigured) {
    throw StateError(
      'The backend API URL is not configured. Run with '
      '--dart-define-from-file=api_env.json (copy api_env.example.json first).',
    );
  }
  try {
    await ApiClient.loadToken();
  } catch (e) {
    debugPrint('Failed to load persisted session token: $e');
  }
  runApp(const MoonAntApp());
}

class MoonAntApp extends StatelessWidget {
  const MoonAntApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => AppDataProvider()),
        ChangeNotifierProvider(create: (_) => SuperAdminDataProvider()),
      ],
      child: MaterialApp(
        title: AppConstants.appFullName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: AppRoutes.splash,
        routes: {
          AppRoutes.splash: (_) => const SplashScreen(),
          AppRoutes.login: (_) => const LoginScreen(),
          AppRoutes.support: (_) => const SupportScreen(),
          AppRoutes.dashboard: (_) => const DashboardScreen(),
          AppRoutes.profile: (_) => const ProfileScreen(),
          AppRoutes.notifications: (_) => const NotificationsScreen(),
          AppRoutes.leave: (_) => const LeaveScreen(),
          AppRoutes.newsEvents: (_) => const NewsEventsScreen(),
          AppRoutes.chatList: (_) => const ChatListScreen(),
          AppRoutes.homework: (_) => const HomeworkScreen(),
          AppRoutes.timetable: (_) => const TimetableScreen(),
          AppRoutes.marks: (_) => const MarksScreen(),
          AppRoutes.calendar: (_) => const CalendarScreen(),
          AppRoutes.fees: (_) => const FeesScreen(),
          AppRoutes.transport: (_) => const TransportScreen(),
          AppRoutes.onlineTest: (_) => const OnlineTestScreen(),
          AppRoutes.attendance: (_) => const AttendanceScreen(),
          AppRoutes.students: (_) => const StudentsScreen(),
          AppRoutes.remark: (_) => const RemarkScreen(),
          AppRoutes.staff: (_) => const StaffManagementScreen(),
          AppRoutes.classIncharge: (_) => const ClassInchargeScreen(),
          AppRoutes.banners: (_) => const BannerManagementScreen(),
          AppRoutes.substituteDuty: (_) => const TeacherAbsenceScreen(),
          AppRoutes.substituteCoverage: (_) => const SubstituteCoverageScreen(),
          AppRoutes.superAdminDashboard: (_) => const SuperAdminDashboardScreen(),
          AppRoutes.schoolsManagement: (_) => const SchoolsManagementScreen(),
          AppRoutes.adminManagement: (_) => const AdminManagementScreen(),
          AppRoutes.adminPermissions: (_) => const AdminPermissionsScreen(),
          AppRoutes.platformAuditLog: (_) => const PlatformAuditLogScreen(),
          AppRoutes.platformSettings: (_) => const PlatformSettingsScreen(),
        },
      ),
    );
  }
}
