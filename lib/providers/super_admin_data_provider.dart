import 'package:flutter/material.dart';
import '../data/repositories/platform_repository.dart';

/// Fronts every Super Admin screen. Only ever calls /platform/* endpoints —
/// never students/parents/staff/attendance/marks/fees — matching the
/// platform-level-only responsibility split from AppDataProvider (used by
/// admin/teacher/parent). Call [initialize] once after a super_admin login
/// or session restore.
class SuperAdminDataProvider extends ChangeNotifier {
  final _repo = PlatformRepository();

  bool isLoading = true;

  List<PlatformSchool> schools = [];
  List<PlatformAdminRow> admins = [];
  List<PlatformAuditEntry> recentActivity = [];

  int get totalSchools => schools.length;
  int get activeSchools => schools.where((s) => s.status == 'active').length;
  int get inactiveSchools => schools.where((s) => s.status != 'active').length;

  int get totalAdmins => admins.length;
  int get activeAdmins => admins.where((a) => a.status == 'active').length;
  int get suspendedAdmins =>
      admins.where((a) => a.status == 'suspended').length;

  List<PlatformAuditEntry> get recentAdminActivity => recentActivity
      .where((e) => e.targetType == 'admin' || e.actorType == 'admin')
      .take(5)
      .toList();

  List<PlatformAuditEntry> get recentSchoolActivity =>
      recentActivity.where((e) => e.targetType == 'school').take(5).toList();

  Future<void> initialize() async {
    isLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.fetchSchools(),
        _repo.fetchAdmins(),
        _repo.fetchAuditLogs(limit: 30),
      ]);
      schools = results[0] as List<PlatformSchool>;
      admins = results[1] as List<PlatformAdminRow>;
      recentActivity = results[2] as List<PlatformAuditEntry>;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Re-fetches everything [initialize] does, without touching [isLoading] —
  /// used for pull-to-refresh on the platform dashboard, which must never
  /// trigger the full-screen loading state.
  Future<void> refreshAll() async {
    final results = await Future.wait([
      _repo.fetchSchools(),
      _repo.fetchAdmins(),
      _repo.fetchAuditLogs(limit: 30),
    ]);
    schools = results[0] as List<PlatformSchool>;
    admins = results[1] as List<PlatformAdminRow>;
    recentActivity = results[2] as List<PlatformAuditEntry>;
    notifyListeners();
  }

  Future<void> refreshSchools() async {
    schools = await _repo.fetchSchools();
    notifyListeners();
  }

  Future<void> refreshAdmins() async {
    admins = await _repo.fetchAdmins();
    notifyListeners();
  }

  Future<void> refreshActivity() async {
    recentActivity = await _repo.fetchAuditLogs(limit: 30);
    notifyListeners();
  }

  Future<void> createSchool(Map<String, dynamic> fields) async {
    await _repo.createSchool(fields);
    await refreshSchools();
  }

  Future<void> updateSchool(String id, Map<String, dynamic> fields) async {
    await _repo.updateSchool(id, fields);
    await refreshSchools();
  }

  Future<void> setSchoolStatus(String id, String status) async {
    await _repo.setSchoolStatus(id, status);
    await refreshSchools();
  }

  Future<void> createAdmin({
    required String name,
    required String phone,
    required String password,
    required String schoolId,
    String? contactEmail,
    String? designation,
  }) async {
    await _repo.createAdmin(
      name: name,
      phone: phone,
      password: password,
      schoolId: schoolId,
      contactEmail: contactEmail,
      designation: designation,
    );
    await refreshAdmins();
  }

  Future<void> updateAdmin(String id, Map<String, dynamic> fields) async {
    await _repo.updateAdmin(id, fields);
    await refreshAdmins();
  }

  Future<void> deleteAdmin(String id) async {
    await _repo.deleteAdmin(id);
    await refreshAdmins();
  }

  Future<void> setAdminStatus(String id, String status) async {
    await _repo.setAdminStatus(id, status);
    await refreshAdmins();
  }

  Future<void> resetAdminPassword(String id, String newPassword) async {
    await _repo.resetAdminPassword(id, newPassword);
  }

  Future<void> reassignAdminSchool(String id, String schoolId) async {
    await _repo.reassignAdminSchool(id, schoolId);
    await refreshAdmins();
  }

  Future<void> setAdminPermissions(
    String id,
    Map<String, bool>? permissions,
  ) async {
    await _repo.setAdminPermissions(id, permissions);
    await refreshAdmins();
  }

  void reset() {
    schools = [];
    admins = [];
    recentActivity = [];
    isLoading = true;
  }
}
