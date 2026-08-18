import '../../core/api_client.dart';

/// One row from `/platform/schools` — school-level fields only, never
/// students/parents/staff. See PlatformDataProvider.
class PlatformSchool {
  final String id;
  final String name;
  final String slug;
  final String? code;
  final String? email;
  final String? phone;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? website;
  final String? logoUrl;
  final String? academicYear;
  final String status;
  final int adminCount;

  PlatformSchool({
    required this.id,
    required this.name,
    required this.slug,
    this.code,
    this.email,
    this.phone,
    this.address,
    this.city,
    this.state,
    this.country,
    this.website,
    this.logoUrl,
    this.academicYear,
    required this.status,
    required this.adminCount,
  });

  factory PlatformSchool.fromRow(Map<String, dynamic> row) => PlatformSchool(
        id: row['id'] as String,
        name: row['name'] as String,
        slug: row['slug'] as String,
        code: row['code'] as String?,
        email: row['email'] as String?,
        phone: row['phone'] as String?,
        address: row['address'] as String?,
        city: row['city'] as String?,
        state: row['state'] as String?,
        country: row['country'] as String?,
        website: row['website'] as String?,
        logoUrl: row['logo_url'] as String?,
        academicYear: row['academic_year'] as String?,
        status: row['status'] as String,
        adminCount: (row['admin_count'] as num?)?.toInt() ?? 0,
      );
}

/// One row from `/platform/admins` — an Admin account and its lifecycle
/// state, never the school's students/parents.
class PlatformAdminRow {
  final String id;
  final String name;
  final String phone;
  final String? email;
  final String schoolId;
  final String schoolName;
  final bool isActive;
  final String status; // active | inactive | suspended
  final Map<String, dynamic>? permissions; // null == every permission granted

  PlatformAdminRow({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    required this.schoolId,
    required this.schoolName,
    required this.isActive,
    required this.status,
    this.permissions,
  });

  factory PlatformAdminRow.fromRow(Map<String, dynamic> row) => PlatformAdminRow(
        id: row['id'] as String,
        name: row['name'] as String,
        phone: row['phone'] as String,
        email: row['email'] as String?,
        schoolId: row['school_id'] as String,
        schoolName: row['school_name'] as String,
        isActive: row['is_active'] as bool,
        status: row['status'] as String,
        permissions: (row['permissions'] as Map?)?.cast<String, dynamic>(),
      );
}

class PlatformAuditEntry {
  final String id;
  final String actorType;
  final String actorLabel;
  final String action;
  final String? targetType;
  final String? targetLabel;
  final DateTime createdAt;

  PlatformAuditEntry({
    required this.id,
    required this.actorType,
    required this.actorLabel,
    required this.action,
    this.targetType,
    this.targetLabel,
    required this.createdAt,
  });

  factory PlatformAuditEntry.fromRow(Map<String, dynamic> row) => PlatformAuditEntry(
        id: row['id'] as String,
        actorType: row['actor_type'] as String,
        actorLabel: row['actor_label'] as String,
        action: row['action'] as String,
        targetType: row['target_type'] as String?,
        targetLabel: row['target_label'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
}

/// The fixed set of Super-Admin-configurable Admin permission keys, grouped
/// exactly as spec section 7 so the UI can render them in the same groups.
const Map<String, List<String>> kAdminPermissionGroups = {
  'School Management': ['school.view', 'school.edit', 'school.settings'],
  'Staff / Teacher Management': ['staff.view', 'staff.create', 'staff.edit', 'staff.delete', 'staff.managePermissions'],
  'Student Management': ['students.view', 'students.create', 'students.edit', 'students.delete'],
  'Parent Management': ['parents.view', 'parents.create', 'parents.edit', 'parents.delete'],
  'Academic Management': ['academics.classes', 'academics.subjects', 'academics.timetable', 'academics.exams', 'academics.assignments', 'academics.marks'],
  'Attendance': ['attendance.manage', 'attendance.view', 'attendance.reports'],
  'Fees': ['fees.manage', 'fees.view', 'fees.reports'],
  'Reports': ['reports.generate', 'reports.export'],
};

/// Everything a Super Admin does: schools, admins (across every school),
/// admin permissions, and platform audit logs. Never touches a student- or
/// parent-scoped endpoint — see backend's denyPlatformAdmin middleware,
/// which would reject it anyway.
class PlatformRepository {
  Future<List<PlatformSchool>> fetchSchools() async {
    final rows = (await ApiClient.get('/platform/schools')) as List;
    return rows.map((r) => PlatformSchool.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<PlatformSchool> createSchool(Map<String, dynamic> fields) async {
    final row = await ApiClient.post('/platform/schools', body: fields);
    return PlatformSchool.fromRow(row as Map<String, dynamic>);
  }

  Future<PlatformSchool> updateSchool(String id, Map<String, dynamic> fields) async {
    final row = await ApiClient.patch('/platform/schools/$id', body: fields);
    return PlatformSchool.fromRow(row as Map<String, dynamic>);
  }

  Future<PlatformSchool> setSchoolStatus(String id, String status) async {
    final row = await ApiClient.post('/platform/schools/$id/status', body: {'status': status});
    return PlatformSchool.fromRow(row as Map<String, dynamic>);
  }

  Future<List<PlatformAdminRow>> fetchAdmins() async {
    final rows = (await ApiClient.get('/platform/admins')) as List;
    return rows.map((r) => PlatformAdminRow.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<PlatformAdminRow> createAdmin({
    required String name,
    required String phone,
    required String password,
    required String schoolId,
    String? contactEmail,
    String? designation,
  }) async {
    final row = await ApiClient.post('/platform/admins', body: {
      'name': name,
      'phone': phone,
      'password': password,
      'school_id': schoolId,
      if (contactEmail != null) 'contact_email': contactEmail,
      if (designation != null) 'designation': designation,
    });
    return PlatformAdminRow.fromRow(row as Map<String, dynamic>);
  }

  Future<PlatformAdminRow> updateAdmin(String id, Map<String, dynamic> fields) async {
    final row = await ApiClient.patch('/platform/admins/$id', body: fields);
    return PlatformAdminRow.fromRow(row as Map<String, dynamic>);
  }

  Future<void> deleteAdmin(String id) async {
    await ApiClient.delete('/platform/admins/$id');
  }

  Future<PlatformAdminRow> setAdminStatus(String id, String status) async {
    final row = await ApiClient.post('/platform/admins/$id/status', body: {'status': status});
    return PlatformAdminRow.fromRow(row as Map<String, dynamic>);
  }

  Future<void> resetAdminPassword(String id, String newPassword) async {
    await ApiClient.patch('/platform/admins/$id/password', body: {'newPassword': newPassword});
  }

  Future<PlatformAdminRow> reassignAdminSchool(String id, String schoolId) async {
    final row = await ApiClient.patch('/platform/admins/$id/school', body: {'school_id': schoolId});
    return PlatformAdminRow.fromRow(row as Map<String, dynamic>);
  }

  /// [permissions] null clears back to "every permission granted".
  Future<PlatformAdminRow> setAdminPermissions(String id, Map<String, bool>? permissions) async {
    final row = await ApiClient.patch('/platform/admins/$id/permissions', body: {'permissions': permissions});
    return PlatformAdminRow.fromRow(row as Map<String, dynamic>);
  }

  Future<List<PlatformAuditEntry>> fetchAuditLogs({int limit = 50}) async {
    final rows = (await ApiClient.get('/platform/audit-logs', query: {'limit': limit})) as List;
    return rows.map((r) => PlatformAuditEntry.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<Map<String, dynamic>> fetchSettings() async {
    return (await ApiClient.get('/platform/settings')) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> values) async {
    return (await ApiClient.patch('/platform/settings', body: values)) as Map<String, dynamic>;
  }
}
