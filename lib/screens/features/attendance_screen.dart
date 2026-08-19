import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../data/repositories/roster_repository.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final records = data.todayAttendance;
    final presentCount = records
        .where((r) => r.status == AttendanceStatus.present)
        .length;
    final substituteContext = data.todaySubstituteAssignment;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Take Attendance'),
        actions: [
          IconButton(icon: const Icon(Icons.more_vert), onPressed: () {}),
        ],
      ),
      body: ResponsiveCenter(
        child: Column(
          children: [
            if (data.myInchargeClassrooms.isNotEmpty)
              _AttendanceReportPanel(
                inchargeClasses: data.myInchargeClassrooms,
              ),
            if (substituteContext != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.tileSubstitute.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.tileSubstitute.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.swap_horiz_outlined, color: AppColors.tileSubstitute),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Substitute Attendance',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            'Class ${substituteContext.classSection}  •  Regular Teacher: ${substituteContext.regularTeacherName}',
                            style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              width: double.infinity,
              color: AppColors.brandYellowPale,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: const [
                  Expanded(
                    child: Text(
                      'Students',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                  Text(
                    'Action',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => runRefresh(context, data.refresh),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: records.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final record = records[i];
                    final isPresent = record.status == AttendanceStatus.present;
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.fieldBorder,
                        child: Icon(Icons.person, color: AppColors.white),
                      ),
                      title: Text(
                        record.student.name.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.2,
                        ),
                      ),
                      subtitle: Text(
                        'Reg No: ${record.student.regNo}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                      trailing: GestureDetector(
                        onTap: () => data.setAttendance(
                          record,
                          isPresent
                              ? AttendanceStatus.absent
                              : AttendanceStatus.present,
                        ),
                        child: Icon(
                          isPresent ? Icons.check : Icons.close,
                          color: isPresent
                              ? AppColors.success
                              : AppColors.danger,
                          size: 26,
                          weight: 700,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      data.submitAttendance();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Attendance saved: $presentCount/${records.length} present',
                          ),
                        ),
                      );
                    },
                    child: const Text('Take Attendance'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Class-incharge-only attendance PDF download (spec: "Attendance PDF
/// Download"). Only ever shown when [inchargeClasses] is non-empty, i.e.
/// the logged-in teacher is the class-incharge of at least one class — the
/// backend independently re-verifies this per request regardless.
class _AttendanceReportPanel extends StatefulWidget {
  final List<ClassRow> inchargeClasses;

  const _AttendanceReportPanel({required this.inchargeClasses});

  @override
  State<_AttendanceReportPanel> createState() => _AttendanceReportPanelState();
}

enum _ReportMode { summary, detailed }

class _AttendanceReportPanelState extends State<_AttendanceReportPanel> {
  late ClassRow _selectedClass = widget.inchargeClasses.first;
  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now();
  _ReportMode _mode = _ReportMode.summary;
  bool _isGenerating = false;
  String? _statusMessage;
  bool _statusIsError = false;

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec', //
  ];
  static const _fullMonthNames = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${_monthNames[d.month - 1]}-${d.year}';

  List<DateTime> get _recentMonths {
    final now = DateTime.now();
    return List.generate(12, (i) => DateTime(now.year, now.month - i, 1));
  }

  void _applyMonth(DateTime monthStart) {
    final lastDay = DateTime(monthStart.year, monthStart.month + 1, 0);
    setState(() {
      _from = monthStart;
      _to = lastDay;
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  String _sanitize(String s) => s
      .replaceAll(RegExp(r'[^a-zA-Z0-9-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  String _buildFilename() {
    final classLabel = '${_selectedClass.name}-${_selectedClass.section}';
    final isFullMonth =
        _from.day == 1 &&
        _to.year == _from.year &&
        _to.month == _from.month &&
        _to.day == DateTime(_from.year, _from.month + 1, 0).day;
    final period = isFullMonth
        ? '${_fullMonthNames[_from.month - 1]}_${_from.year}'
        : '${_fmt(_from).replaceAll('-', '-')}_to_${_fmt(_to)}';
    return '${_sanitize(classLabel)}_Attendance_${_sanitize(period)}.pdf';
  }

  Future<void> _download() async {
    if (_from.isAfter(_to)) {
      setState(() {
        _statusIsError = true;
        _statusMessage = 'The start date must be before the end date.';
      });
      return;
    }
    setState(() {
      _isGenerating = true;
      _statusMessage = 'Generating PDF...';
      _statusIsError = false;
    });
    try {
      final data = context.read<AppDataProvider>();
      final Uint8List bytes = await data.downloadAttendanceReport(
        classId: _selectedClass.id,
        from: _from,
        to: _to,
        mode: _mode == _ReportMode.summary ? 'summary' : 'detailed',
      );
      await Printing.sharePdf(bytes: bytes, filename: _buildFilename());
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Attendance PDF generated successfully.';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        // ApiException's message is already a user-safe string set by the
        // backend (e.g. "No attendance records found for the selected
        // period.") — never a raw stack trace or DB error.
        _statusMessage = e.toString();
      });
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Download Attendance PDF',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 10),
          if (widget.inchargeClasses.length > 1) ...[
            const Text(
              'Select Class',
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
            DropdownButtonFormField<ClassRow>(
              initialValue: _selectedClass,
              items: widget.inchargeClasses
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text('${c.name} - ${c.section}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) =>
                  setState(() => _selectedClass = v ?? _selectedClass),
            ),
            const SizedBox(height: 10),
          ] else
            Text(
              'Class: ${_selectedClass.name} - ${_selectedClass.section}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          const SizedBox(height: 10),
          const Text(
            'Quick Select Month',
            style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
          ),
          DropdownButtonFormField<DateTime>(
            initialValue: null,
            hint: const Text('Choose a month...'),
            items: _recentMonths
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: Text('${_fullMonthNames[m.month - 1]} ${m.year}'),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) _applyMonth(v);
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickDate(isFrom: true),
                  child: Text('From: ${_fmt(_from)}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickDate(isFrom: false),
                  child: Text('To: ${_fmt(_to)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SegmentedButton<_ReportMode>(
            segments: const [
              ButtonSegment(value: _ReportMode.summary, label: Text('Summary')),
              ButtonSegment(
                value: _ReportMode.detailed,
                label: Text('Detailed'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isGenerating ? null : _download,
              icon: _isGenerating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined),
              label: Text(
                _isGenerating ? 'Generating PDF...' : 'Download Attendance PDF',
              ),
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusMessage!,
              style: TextStyle(
                fontSize: 12.5,
                color: _statusIsError ? AppColors.danger : AppColors.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
