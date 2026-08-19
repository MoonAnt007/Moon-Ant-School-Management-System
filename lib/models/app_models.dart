/// All domain model classes for Moon Ant School Management App.
/// Plain data records — JSON<->model mapping lives in lib/data/repositories/,
/// keeping these free of any Supabase-specific concerns.
library;

enum UserRole { parent, teacher, admin, superAdmin }

/// Backend role strings use snake_case ('super_admin'), which isn't a valid
/// exact match for UserRole.values.byName — this maps both directions.
extension UserRoleWire on UserRole {
  static UserRole fromWire(String value) => switch (value) {
        'super_admin' => UserRole.superAdmin,
        _ => UserRole.values.byName(value),
      };
}

class AppUser {
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final String designation; // e.g. "Senior Teacher" or "Parent"

  const AppUser({
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.designation,
  });
}

class StudentModel {
  final String id;
  String name;
  String className;
  String section;
  String rollNo;
  String regNo;
  String fatherName;
  String motherName;
  String dob;
  String address;
  String fatherPhone;

  StudentModel({
    required this.id,
    required this.name,
    required this.className,
    required this.section,
    required this.rollNo,
    required this.regNo,
    required this.fatherName,
    required this.motherName,
    required this.dob,
    required this.address,
    required this.fatherPhone,
  });
}

class TeacherModel {
  final String id;
  String name;
  String email;
  String phone;
  String subject;
  String designation;
  String? classIncharge; // "Class - Section", e.g. "VIII - A", or null

  TeacherModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.subject,
    required this.designation,
    this.classIncharge,
  });
}

class BannerItem {
  final String id;
  final String title;
  final String timeAgo;
  final String description;
  final List<String> gradient; // hex colors for a decorative gradient card

  const BannerItem({
    required this.id,
    required this.title,
    required this.timeAgo,
    required this.description,
    required this.gradient,
  });
}

class NotificationItem {
  final String id;
  final String title;
  final String message;
  final String time;
  bool isRead;

  NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
  });
}

enum LeaveStatus { pending, approved, rejected }

class LeaveRequest {
  final String? id;
  final String studentId;
  final String studentName;
  final String fromDate;
  final String toDate;
  final String reason;
  LeaveStatus status;

  LeaveRequest({
    this.id,
    required this.studentId,
    required this.studentName,
    required this.fromDate,
    required this.toDate,
    required this.reason,
    this.status = LeaveStatus.pending,
  });
}

class NewsEvent {
  final String id;
  final String title;
  final String date;
  final String category; // News / Event
  final String description;

  const NewsEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.category,
    required this.description,
  });
}

class ChatThread {
  final String id;
  final String name;
  final String role;
  final List<ChatMessage> messages;

  ChatThread({
    required this.id,
    required this.name,
    required this.role,
    required this.messages,
  });

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;
}

class ChatMessage {
  final String id;
  final String text;
  final bool isMe;
  final String time;

  const ChatMessage({required this.id, required this.text, required this.isMe, required this.time});
}

class HomeworkItem {
  final String? id;
  final String subject;
  final String className;
  final String date;
  final String description;
  bool isCompleted;

  HomeworkItem({
    this.id,
    required this.subject,
    required this.className,
    required this.date,
    required this.description,
    this.isCompleted = false,
  });
}

class TimetableSlot {
  final String? id;
  String time;
  String subject;
  String teacher; // display name; the repository resolves this to a teacher_id by name at write time

  TimetableSlot({this.id, required this.time, required this.subject, required this.teacher});
}

class MarksItem {
  final String id;
  final String subject;
  final int marksObtained;
  final int totalMarks;
  final String grade;

  const MarksItem({
    required this.id,
    required this.subject,
    required this.marksObtained,
    required this.totalMarks,
    required this.grade,
  });
}

class FeeDetail {
  final String id;
  final String term;
  final int totalAmount;
  int paidAmount;
  final String dueDate;

  FeeDetail({
    required this.id,
    required this.term,
    required this.totalAmount,
    required this.paidAmount,
    required this.dueDate,
  });

  int get pendingAmount => totalAmount - paidAmount;
  bool get isFullyPaid => pendingAmount <= 0;
}

class TransportInfo {
  final String routeNo;
  final String vehicleNo;
  final String driverName;
  final String driverPhone;
  final String pickupPoint;
  final String pickupTime;

  const TransportInfo({
    required this.routeNo,
    required this.vehicleNo,
    required this.driverName,
    required this.driverPhone,
    required this.pickupPoint,
    required this.pickupTime,
  });
}

class CalendarEventItem {
  final String id;
  final DateTime date;
  final String title;
  final String type; // Holiday / Exam / Event

  const CalendarEventItem({required this.id, required this.date, required this.title, required this.type});
}

class OnlineTestItem {
  final String id;
  final String title;
  final String subject;
  final String date;
  final int durationMinutes;
  final int totalMarks;
  final int? scoreObtained; // null if not yet attempted

  const OnlineTestItem({
    required this.id,
    required this.title,
    required this.subject,
    required this.date,
    required this.durationMinutes,
    required this.totalMarks,
    this.scoreObtained,
  });

  bool get isCompleted => scoreObtained != null;
}

enum AttendanceStatus { present, absent }

class AttendanceRecord {
  final StudentModel student;
  AttendanceStatus status;

  AttendanceRecord({required this.student, this.status = AttendanceStatus.present});
}

/// Teacher-side counterpart to [LeaveRequest] (which is student-only) — see
/// backend's TeacherAbsence model. Raising one is the event that triggers
/// automatic substitute search once it reaches [LeaveStatus.approved]:
/// immediately when an admin creates it, or after admin review when the
/// teacher self-requests it.
class TeacherAbsence {
  final String? id;
  final String teacherId;
  final String teacherName;
  final String fromDate;
  final String toDate;
  final String reason;
  LeaveStatus status;

  TeacherAbsence({
    this.id,
    required this.teacherId,
    required this.teacherName,
    required this.fromDate,
    required this.toDate,
    required this.reason,
    this.status = LeaveStatus.pending,
  });
}

enum SubstituteStatus { active, cancelled, noSubstituteFound }

/// One class's substitute-attendance situation for one date — mirrors the
/// backend's AttendanceAssignment (one row per class+date). A class with no
/// row at all for a given date is having a normal day (its regular/incharge
/// teacher is present) — that's not represented by an absence of an instance
/// of this class, not a "status" value.
class SubstituteAssignment {
  final String id;
  final String classId;
  final String classSection; // "Name - Section"
  final String assignmentDate; // "YYYY-MM-DD"
  final String regularTeacherName;
  final String? substituteTeacherId;
  final String? substituteTeacherName;
  SubstituteStatus status;
  final String assignmentMethod; // 'auto' | 'manual'

  SubstituteAssignment({
    required this.id,
    required this.classId,
    required this.classSection,
    required this.assignmentDate,
    required this.regularTeacherName,
    this.substituteTeacherId,
    this.substituteTeacherName,
    this.status = SubstituteStatus.active,
    this.assignmentMethod = 'auto',
  });
}

class RemarkItem {
  final String? id;
  final String studentId;
  final String studentName;
  final String remark;
  final String type; // Positive / Needs Improvement
  final String date;

  const RemarkItem({
    this.id,
    required this.studentId,
    required this.studentName,
    required this.remark,
    required this.type,
    required this.date,
  });
}
