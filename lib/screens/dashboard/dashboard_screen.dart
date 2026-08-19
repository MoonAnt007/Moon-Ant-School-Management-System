import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/banner_carousel.dart';
import '../../widgets/dashboard_tile.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  List<DashboardTileConfig> _parentTiles(AppDataProvider data) => [
    DashboardTileConfig(
      label: 'Notifications',
      icon: Icons.campaign_outlined,
      color: AppColors.tileNotifications,
      route: AppRoutes.notifications,
      badge: data.unreadNotificationCount,
    ),
    DashboardTileConfig(
      label: 'Leave',
      icon: Icons.sick_outlined,
      color: AppColors.tileLeave,
      route: AppRoutes.leave,
    ),
    DashboardTileConfig(
      label: 'News & Events',
      icon: Icons.event_note_outlined,
      color: AppColors.tileNewsEvents,
      route: AppRoutes.newsEvents,
    ),
    DashboardTileConfig(
      label: 'Chat',
      icon: Icons.chat_bubble_outline,
      color: AppColors.tileChat,
      route: AppRoutes.chatList,
    ),
    DashboardTileConfig(
      label: 'Homework',
      icon: Icons.menu_book_outlined,
      color: AppColors.tileHomework,
      route: AppRoutes.homework,
      badge: data.homework.where((h) => !h.isCompleted).length,
    ),
    DashboardTileConfig(
      label: 'Time Table',
      icon: Icons.calendar_view_week_outlined,
      color: AppColors.tileTimetable,
      route: AppRoutes.timetable,
    ),
    DashboardTileConfig(
      label: 'Marks',
      icon: Icons.grading_outlined,
      color: AppColors.tileMarks,
      route: AppRoutes.marks,
    ),
    DashboardTileConfig(
      label: 'Calendar',
      icon: Icons.calendar_month_outlined,
      color: AppColors.tileCalendar,
      route: AppRoutes.calendar,
    ),
    DashboardTileConfig(
      label: 'Fees',
      icon: Icons.account_balance_wallet_outlined,
      color: AppColors.tileFees,
      route: AppRoutes.fees,
    ),
    DashboardTileConfig(
      label: 'Online Test',
      icon: Icons.quiz_outlined,
      color: AppColors.tileOnlineTest,
      route: AppRoutes.onlineTest,
    ),
    DashboardTileConfig(
      label: 'Transport',
      icon: Icons.directions_bus_filled_outlined,
      color: AppColors.tileTransport,
      route: AppRoutes.transport,
    ),
  ];

  List<DashboardTileConfig> _teacherTiles(AppDataProvider data) => [
    DashboardTileConfig(
      label: 'Notifications',
      icon: Icons.campaign_outlined,
      color: AppColors.tileNotifications,
      route: AppRoutes.notifications,
      badge: data.unreadNotificationCount,
    ),
    DashboardTileConfig(
      label: 'News & Events',
      icon: Icons.event_note_outlined,
      color: AppColors.tileNewsEvents,
      route: AppRoutes.newsEvents,
    ),
    DashboardTileConfig(
      label: 'Homework',
      icon: Icons.menu_book_outlined,
      color: AppColors.tileHomework,
      route: AppRoutes.homework,
    ),
    DashboardTileConfig(
      label: 'Students',
      icon: Icons.groups_outlined,
      color: AppColors.tileStudents,
      route: AppRoutes.students,
    ),
    DashboardTileConfig(
      label: 'Attendance',
      icon: Icons.check_circle_outline,
      color: AppColors.tileAttendance,
      route: AppRoutes.attendance,
    ),
    DashboardTileConfig(
      label: 'Substitute Duty',
      icon: Icons.swap_horiz_outlined,
      color: AppColors.tileSubstitute,
      route: AppRoutes.substituteDuty,
      badge: data.pendingSubstituteDutyCount,
    ),
    DashboardTileConfig(
      label: 'Time Table',
      icon: Icons.calendar_view_week_outlined,
      color: AppColors.tileTimetable,
      route: AppRoutes.timetable,
    ),
    DashboardTileConfig(
      label: 'Marks',
      icon: Icons.grading_outlined,
      color: AppColors.tileMarks,
      route: AppRoutes.marks,
    ),
    DashboardTileConfig(
      label: 'Calendar',
      icon: Icons.calendar_month_outlined,
      color: AppColors.tileCalendar,
      route: AppRoutes.calendar,
    ),
    DashboardTileConfig(
      label: 'Remark',
      icon: Icons.rate_review_outlined,
      color: AppColors.tileRemark,
      route: AppRoutes.remark,
    ),
  ];

  List<DashboardTileConfig> _adminTiles(AppDataProvider data) => [
    DashboardTileConfig(
      label: 'Notifications',
      icon: Icons.campaign_outlined,
      color: AppColors.tileNotifications,
      route: AppRoutes.notifications,
      badge: data.unreadNotificationCount,
    ),
    DashboardTileConfig(
      label: 'Staff',
      icon: Icons.badge_outlined,
      color: AppColors.tileStaff,
      route: AppRoutes.staff,
    ),
    DashboardTileConfig(
      label: 'Posters',
      icon: Icons.wallpaper_outlined,
      color: AppColors.tileBanners,
      route: AppRoutes.banners,
    ),
    DashboardTileConfig(
      label: 'Class Incharge',
      icon: Icons.groups_2_outlined,
      color: AppColors.tileClassIncharge,
      route: AppRoutes.classIncharge,
    ),
    DashboardTileConfig(
      label: 'Students',
      icon: Icons.groups_outlined,
      color: AppColors.tileStudents,
      route: AppRoutes.students,
    ),
    DashboardTileConfig(
      label: 'News & Events',
      icon: Icons.event_note_outlined,
      color: AppColors.tileNewsEvents,
      route: AppRoutes.newsEvents,
    ),
    DashboardTileConfig(
      label: 'Time Table',
      icon: Icons.calendar_view_week_outlined,
      color: AppColors.tileTimetable,
      route: AppRoutes.timetable,
    ),
    DashboardTileConfig(
      label: 'Calendar',
      icon: Icons.calendar_month_outlined,
      color: AppColors.tileCalendar,
      route: AppRoutes.calendar,
    ),
    DashboardTileConfig(
      label: 'Fees',
      icon: Icons.account_balance_wallet_outlined,
      color: AppColors.tileFees,
      route: AppRoutes.fees,
    ),
    DashboardTileConfig(
      label: 'Teacher Absences',
      icon: Icons.event_busy_outlined,
      color: AppColors.tileSubstitute,
      route: AppRoutes.substituteDuty,
      badge: data.pendingAbsenceReviewCount,
    ),
    DashboardTileConfig(
      label: 'Substitutes',
      icon: Icons.swap_horiz_outlined,
      color: AppColors.tileSubstituteCoverage,
      route: AppRoutes.substituteCoverage,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final data = context.watch<AppDataProvider>();
    final tiles = switch (auth.role) {
      UserRole.teacher => _teacherTiles(data),
      UserRole.admin => _adminTiles(data),
      UserRole.parent => _parentTiles(data),
      // A super_admin is routed straight to SuperAdminDashboardScreen and
      // never reaches this tile-based dashboard — see splash/login screens.
      UserRole.superAdmin => const <DashboardTileConfig>[],
    };
    final isWide = context.isWide;

    final appBar = AppBar(
      title: Text(auth.schoolName),
      automaticallyImplyLeading: !isWide,
      leading: isWide
          ? null
          : Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
      actions: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => Navigator.pushNamed(context, AppRoutes.chatList),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.brandYellow, width: 1.5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 6),
      ],
    );

    final content = RefreshIndicator(
      onRefresh: () => runRefresh(context, data.refresh),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ResponsiveCenter(
          maxWidth: 1000,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BannerCarousel(banners: data.banners),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: responsiveGridColumns(
                      context,
                      mobile: 3,
                      tablet: 4,
                      desktop: 5,
                    ),
                    childAspectRatio: 0.92,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                  ),
                  itemCount: tiles.length,
                  itemBuilder: (context, i) {
                    final tile = tiles[i];
                    return DashboardTile(
                      config: tile,
                      onTap: () => Navigator.pushNamed(context, tile.route),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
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
