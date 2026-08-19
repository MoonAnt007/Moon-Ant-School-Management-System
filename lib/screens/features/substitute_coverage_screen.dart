import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_colors.dart';
import '../../core/responsive.dart';
import '../../models/app_models.dart';
import '../../providers/app_data_provider.dart';
import '../../widgets/feature_scaffold.dart';

/// Admin-only attendance coverage table (spec section 19/20): every class
/// for one date, its regular teacher, and its substitute situation if any —
/// a class with no coverage row is having a normal day. Reuses the existing
/// admin dropdown/bottom-sheet pattern (see ClassInchargeScreen) for manual
/// reassign/cancel.
class SubstituteCoverageScreen extends StatefulWidget {
  const SubstituteCoverageScreen({super.key});

  @override
  State<SubstituteCoverageScreen> createState() => _SubstituteCoverageScreenState();
}

class _SubstituteCoverageScreenState extends State<SubstituteCoverageScreen> {
  // UTC-based, matching the backend's today() convention (see
  // AppDataProvider.todayIso) — not local device time, so the default view
  // matches whatever date the backend actually resolves assignments under.
  late DateTime _date = DateTime.parse(AppDataProvider.todayIso());
  List<SubstituteAssignment> _coverage = [];
  bool _isLoading = true;
  String? _error;

  String get _dateIso =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = context.read<AppDataProvider>();
      final rows = await data.fetchSubstituteCoverage(date: _dateIso);
      if (!mounted) return;
      setState(() {
        _coverage = rows;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _date = picked);
    await _load();
  }

  Color _statusColor(SubstituteStatus status) => switch (status) {
        SubstituteStatus.active => AppColors.success,
        SubstituteStatus.cancelled => AppColors.inkSoft,
        SubstituteStatus.noSubstituteFound => AppColors.danger,
      };

  String _statusLabel(SubstituteStatus status) => switch (status) {
        SubstituteStatus.active => 'Assigned',
        SubstituteStatus.cancelled => 'Cancelled',
        SubstituteStatus.noSubstituteFound => 'Pending',
      };

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final classrooms = data.classrooms;
    final coverageByClassId = {for (final c in _coverage) c.classId: c};

    return FeatureScaffold(
      title: 'Substitute Coverage',
      onRefresh: _load,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 16),
              label: Text('Date: $_dateIso'),
            ),
          ),
          if (_isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Expanded(child: Center(child: Text('Could not load coverage: $_error')))
          else if (classrooms.isEmpty)
            const Expanded(
              child: RefreshableEmptyState(icon: Icons.groups_2_outlined, message: 'No classes found.'),
            )
          else
            Expanded(
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                itemCount: classrooms.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final classroom = classrooms[i];
                  final coverage = coverageByClassId[classroom.id];
                  final incharge = data.inchargeOf(classroom.classSection);
                  return Card(
                    child: ListTile(
                      title: Text(classroom.classSection, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        coverage == null
                            ? 'Regular Teacher: ${incharge?.name ?? '—'}'
                            : 'Regular: ${coverage.regularTeacherName}  •  Substitute: ${coverage.substituteTeacherName ?? '—'}',
                        style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                      ),
                      trailing: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: (coverage == null ? AppColors.inkSoft : _statusColor(coverage.status)).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              coverage == null ? 'Normal' : _statusLabel(coverage.status),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: coverage == null ? AppColors.inkSoft : _statusColor(coverage.status),
                              ),
                            ),
                          ),
                          if (coverage != null && coverage.status != SubstituteStatus.cancelled)
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _showReassignSheet(context, data, coverage),
                            ),
                        ],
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

  void _showReassignSheet(BuildContext context, AppDataProvider data, SubstituteAssignment coverage) {
    String? selectedTeacherId = coverage.substituteTeacherId;

    showResponsiveFormSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${coverage.classSection} — Reassign Substitute',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: selectedTeacherId,
                decoration: const InputDecoration(hintText: 'Substitute Teacher'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
                  ...data.teachers.map(
                    (t) => DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
                  ),
                ],
                onChanged: (v) => setSheetState(() => selectedTeacherId = v),
              ),
              const SizedBox(height: 6),
              const Text(
                'The backend still rejects a teacher who is absent or already busy at this class\'s period.',
                style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                      ),
                      onPressed: () async {
                        await runFormSubmit(context, () => data.cancelSubstituteAssignment(coverage.id));
                        await _load();
                      },
                      child: const Text('Cancel Assignment'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await runFormSubmit(context, () => data.reassignSubstitute(coverage.id, selectedTeacherId));
                        await _load();
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
