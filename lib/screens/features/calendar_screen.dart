import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime(2026, 8, 6);
  DateTime? _selectedDay;

  Color _typeColor(String type) {
    switch (type) {
      case 'Holiday':
        return AppColors.tileLeave;
      case 'Exam':
        return AppColors.tileCalendar;
      default:
        return AppColors.tileNewsEvents;
    }
  }

  List<CalendarEventItem> _eventsFor(
    DateTime day,
    List<CalendarEventItem> all,
  ) {
    return all
        .where(
          (e) =>
              e.date.year == day.year &&
              e.date.month == day.month &&
              e.date.day == day.day,
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final events = context.watch<AppDataProvider>().calendarEvents;
    final selected = _selectedDay ?? _focusedDay;
    final selectedEvents = _eventsFor(selected, events);

    return FeatureScaffold(
      title: 'Calendar',
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: TableCalendar(
                firstDay: DateTime(2026, 1, 1),
                lastDay: DateTime(2026, 12, 31),
                focusedDay: _focusedDay,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                },
                eventLoader: (day) => _eventsFor(day, events),
                calendarStyle: const CalendarStyle(
                  selectedDecoration: BoxDecoration(
                    color: AppColors.brandYellowDark,
                    shape: BoxShape.circle,
                  ),
                  todayDecoration: BoxDecoration(
                    color: AppColors.brandYellowPale,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(color: AppColors.ink),
                  markerDecoration: BoxDecoration(
                    color: AppColors.tileCalendar,
                    shape: BoxShape.circle,
                  ),
                ),
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () =>
                  runRefresh(context, context.read<AppDataProvider>().refresh),
              child: selectedEvents.isEmpty
                  ? const RefreshableEmptyState(
                      icon: Icons.event_busy_outlined,
                      message: 'No events on this day.',
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: selectedEvents.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final e = selectedEvents[i];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: _typeColor(e.type),
                              child: const Icon(
                                Icons.event,
                                color: AppColors.white,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              e.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(e.type),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
