import 'dart:math';
import '../../core/api_client.dart';
import '../../models/app_models.dart';

/// One row from the `classes` table, cached in memory by [RosterRepository]
/// callers so "ClassName - Section" strings (the app's UI-facing class key,
/// unchanged from the old mock data) can be resolved to/from a real class_id.
class ClassRow {
  final String id;
  final String name;
  final String section;
  final String academicYear;
  final String? inchargeTeacherId;

  ClassRow({required this.id, required this.name, required this.section, required this.academicYear, this.inchargeTeacherId});

  String get classSection => '$name - $section';

  factory ClassRow.fromRow(Map<String, dynamic> row) => ClassRow(
        id: row['id'] as String,
        name: row['name'] as String,
        section: row['section'] as String,
        academicYear: row['academic_year'] as String,
        inchargeTeacherId: row['incharge_teacher_id'] as String?,
      );
}

/// Handles the school's org data: classes, subjects, students, teachers.
/// Every lookup is scoped by the backend's authorization checks — a parent's
/// `fetchStudents()` naturally returns only their own child(ren), a
/// teacher's only their own classes, with no client-side filtering needed.
class RosterRepository {
  Future<Map<String, dynamic>> fetchMyProfile() async {
    return (await ApiClient.get('/profiles/me')) as Map<String, dynamic>;
  }

  Future<String> fetchSchoolName(String schoolId) async {
    final row = await ApiClient.get('/schools/$schoolId');
    return row['name'] as String;
  }

  Future<List<ClassRow>> fetchClasses() async {
    final rows = (await ApiClient.get('/classes')) as List;
    return rows.map((r) => ClassRow.fromRow(r as Map<String, dynamic>)).toList();
  }

  /// Finds an existing class matching "Name - Section" (current academic
  /// year), or creates one — used when a screen's free-text class field
  /// names a class/section that doesn't exist in the DB yet.
  Future<ClassRow> resolveOrCreateClass(
    String classSection, {
    required String schoolId,
    required String academicYear,
  }) async {
    final parts = classSection.split(' - ');
    final name = parts.isNotEmpty ? parts[0].trim() : classSection.trim();
    final section = parts.length > 1 ? parts[1].trim() : '';

    final row = await ApiClient.post('/classes/resolve', body: {
      'name': name,
      'section': section,
      'academic_year': academicYear,
    });
    return ClassRow.fromRow(row as Map<String, dynamic>);
  }

  Future<void> setClassIncharge(String classId, String? teacherId) async {
    await ApiClient.patch('/classes/$classId', body: {'incharge_teacher_id': teacherId});
  }

  /// Explicitly adds a new classroom (as opposed to [resolveOrCreateClass],
  /// which silently reuses a matching one) — used by the "Add Classroom" form.
  Future<ClassRow> createClass({
    required String schoolId,
    required String name,
    required String section,
    required String academicYear,
  }) async {
    final row = await ApiClient.post('/classes', body: {
      'name': name,
      'section': section,
      'academic_year': academicYear,
    });
    return ClassRow.fromRow(row as Map<String, dynamic>);
  }

  Future<void> updateClassDetails(String classId, {required String name, required String section}) async {
    await ApiClient.patch('/classes/$classId', body: {'name': name, 'section': section});
  }

  Future<void> deactivateClass(String classId) async {
    await ApiClient.patch('/classes/$classId', body: {'is_active': false});
  }

  Future<Map<String, String>> fetchSubjectNamesById() async {
    final rows = (await ApiClient.get('/subjects')) as List;
    return {for (final r in rows) r['id'] as String: r['name'] as String};
  }

  /// Finds a subject by case-insensitive name, or creates one — used for the
  /// free-text subject fields on Homework/Timetable.
  Future<String> resolveOrCreateSubject(String name, {required String schoolId}) async {
    final row = await ApiClient.post('/subjects/resolve', body: {'name': name.trim()});
    return row['id'] as String;
  }

  StudentModel _studentFromRow(Map<String, dynamic> row, Map<String, ClassRow> classesById) {
    final klass = classesById[row['class_id']];
    return StudentModel(
      id: row['id'] as String,
      name: row['name'] as String,
      className: klass?.name ?? '',
      section: klass?.section ?? '',
      rollNo: row['roll_no'] as String,
      regNo: row['reg_no'] as String,
      fatherName: (row['father_name'] as String?) ?? '',
      motherName: (row['mother_name'] as String?) ?? '',
      dob: (row['dob'] as String?) ?? '',
      address: (row['address'] as String?) ?? '',
      fatherPhone: (row['father_phone'] as String?) ?? '',
    );
  }

  Future<List<StudentModel>> fetchStudents(Map<String, ClassRow> classesById) async {
    final rows = (await ApiClient.get('/students')) as List;
    return rows.map((r) => _studentFromRow(r as Map<String, dynamic>, classesById)).toList();
  }

  Future<StudentModel> addStudent(
    StudentModel student,
    Map<String, ClassRow> classesById, {
    required String schoolId,
    required String classId,
  }) async {
    final row = await ApiClient.post('/students', body: {
      'class_id': classId,
      'name': student.name,
      'roll_no': student.rollNo,
      'reg_no': student.regNo,
      'father_name': student.fatherName,
      'mother_name': student.motherName,
      'dob': student.dob.isEmpty ? null : student.dob,
      'address': student.address,
      'father_phone': student.fatherPhone,
    });
    return _studentFromRow(row as Map<String, dynamic>, classesById);
  }

  Future<void> updateStudent(StudentModel student, {String? classId}) async {
    await ApiClient.patch('/students/${student.id}', body: {
      'name': student.name,
      if (classId != null) 'class_id': classId,
      'roll_no': student.rollNo,
      'reg_no': student.regNo,
      'father_name': student.fatherName,
      'mother_name': student.motherName,
      'dob': student.dob.isEmpty ? null : student.dob,
      'address': student.address,
      'father_phone': student.fatherPhone,
    });
  }

  Future<void> deleteStudent(String id) async {
    await ApiClient.patch('/students/$id', body: {'is_active': false});
  }

  TeacherModel _teacherFromRow(
    Map<String, dynamic> row,
    Map<String, String> subjectNamesById,
    List<ClassRow> classes,
  ) {
    ClassRow? incharge;
    for (final c in classes) {
      if (c.inchargeTeacherId == row['id']) {
        incharge = c;
        break;
      }
    }
    return TeacherModel(
      id: row['id'] as String,
      name: row['name'] as String,
      email: (row['contact_email'] as String?) ?? '',
      phone: row['phone'] as String,
      subject: subjectNamesById[row['subject_id']] ?? '',
      designation: (row['designation'] as String?) ?? '',
      classIncharge: incharge?.classSection,
    );
  }

  Future<List<TeacherModel>> fetchTeachers(Map<String, String> subjectNamesById, List<ClassRow> classes) async {
    final rows = (await ApiClient.get('/profiles', query: {'role': 'teacher', 'is_active': 'true'})) as List;
    return rows.map((r) => _teacherFromRow(r as Map<String, dynamic>, subjectNamesById, classes)).toList();
  }

  /// Creates a real login account for a new teacher via POST /admin/provision-account
  /// (profiles has no client-writable insert path — this is the only way a
  /// new staff account gets created). Returns the generated temporary
  /// password so the caller can show it to the admin to hand to the teacher.
  Future<({TeacherModel teacher, String temporaryPassword})> provisionTeacher(
    TeacherModel teacher, {
    required String subjectId,
    required List<String> classIds,
  }) async {
    final password = _generateTemporaryPassword();
    final response = await ApiClient.post('/admin/provision-account', body: {
      'role': 'teacher',
      'name': teacher.name,
      'phone': teacher.phone,
      'password': password,
      'designation': teacher.designation,
      'contact_email': teacher.email,
      'subject_id': subjectId,
      'class_subject_assignments': classIds.map((id) => {'class_id': id, 'subject_id': subjectId}).toList(),
    });
    final newId = response['profile_id'] as String;
    return (
      teacher: TeacherModel(
        id: newId,
        name: teacher.name,
        email: teacher.email,
        phone: teacher.phone,
        subject: teacher.subject,
        designation: teacher.designation,
        classIncharge: teacher.classIncharge,
      ),
      temporaryPassword: password,
    );
  }

  /// Creates a real login account for a student's parent via the same
  /// POST /admin/provision-account path used for teachers — the backend
  /// additionally allows this call from the student's own class-incharge
  /// teacher (not just an admin), scoped to that one student.
  Future<String> provisionParent({
    required String studentId,
    required String name,
    required String phone,
  }) async {
    final password = _generateTemporaryPassword();
    await ApiClient.post('/admin/provision-account', body: {
      'role': 'parent',
      'name': name,
      'phone': phone,
      'password': password,
      'designation': 'Parent',
      'guardian_links': [
        {'student_id': studentId, 'relationship': 'guardian', 'is_primary': true},
      ],
    });
    return password;
  }

  String _generateTemporaryPassword() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
    final rand = Random.secure();
    return List.generate(10, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  Future<void> updateTeacher(TeacherModel teacher, {String? subjectId}) async {
    await ApiClient.patch('/profiles/${teacher.id}', body: {
      'name': teacher.name,
      'phone': teacher.phone,
      'contact_email': teacher.email,
      'designation': teacher.designation,
      if (subjectId != null) 'subject_id': subjectId,
    });
  }

  Future<void> deactivateTeacher(String id) async {
    await ApiClient.patch('/profiles/$id', body: {'is_active': false});
  }

  /// Grants a teacher permission (via teacher_class_subjects) to teach their
  /// subject in [classId] — required before they can mark attendance, enter
  /// marks, or assign homework there (enforced by the backend).
  Future<void> grantTeachingAssignment({required String teacherId, required String classId, required String subjectId}) async {
    await ApiClient.post('/teacher-class-subjects', body: {
      'teacher_id': teacherId,
      'class_id': classId,
      'subject_id': subjectId,
    });
  }
}
