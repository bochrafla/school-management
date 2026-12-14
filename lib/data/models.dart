import '../domain/enums.dart';

/// Row models. Pure Dart (they read the `Map` of a `QueryRow`), so they are analyzed and unit-tested
/// without Flutter. SUM() over an empty set is NULL in SQL, hence every number defaults to 0.
typedef DbRow = Map<String, Object?>;

int _i(DbRow r, String k) => (r[k] as num?)?.toInt() ?? 0;
int? _iN(DbRow r, String k) => (r[k] as num?)?.toInt();
String _s(DbRow r, String k) => (r[k] as String?) ?? '';
String? _sN(DbRow r, String k) => r[k] as String?;

T _enum<T extends Enum>(List<T> values, String? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

class StudentFilter {
  const StudentFilter({this.category, this.status = 'active', this.groupId, this.search = ''});
  final StudentCategory? category;
  final String status; // 'active' | 'inactive' | 'all'
  final int? groupId;
  final String search;

  StudentFilter copyWith({Object? category = _keep, String? status, Object? groupId = _keep, String? search}) => StudentFilter(
        category: identical(category, _keep) ? this.category : category as StudentCategory?,
        status: status ?? this.status,
        groupId: identical(groupId, _keep) ? this.groupId : groupId as int?,
        search: search ?? this.search,
      );

  @override
  bool operator ==(Object o) =>
      o is StudentFilter && o.category == category && o.status == status && o.groupId == groupId && o.search == search;
  @override
  int get hashCode => Object.hash(category, status, groupId, search);
}

const Object _keep = Object();

class StudentRow {
  StudentRow.fromRow(DbRow r)
      : id = _i(r, 'id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        status = _enum(StudentStatus.values, _sN(r, 'status'), StudentStatus.active),
        phone = _sN(r, 'phone'),
        motherPhone = _sN(r, 'mother_phone'),
        registrationDate = _s(r, 'registration_date'),
        groupId = _iN(r, 'group_id'),
        groupName = _sN(r, 'group_name'),
        memorizationLevel = _sN(r, 'memorization_level'),
        revisionLevel = _sN(r, 'revision_level');

  final int id;
  final String code, firstName, lastName, registrationDate;
  final StudentCategory category;
  final StudentStatus status;
  final String? phone, motherPhone, groupName, memorizationLevel, revisionLevel;
  final int? groupId;
  String get fullName => '$firstName $lastName';
}

class StudentDetail {
  StudentDetail.fromRow(DbRow r)
      : id = _i(r, 'id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        dateOfBirth = _sN(r, 'date_of_birth'),
        registrationDate = _s(r, 'registration_date'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        status = _enum(StudentStatus.values, _sN(r, 'status'), StudentStatus.active),
        phone = _sN(r, 'phone'),
        motherPhone = _sN(r, 'mother_phone'),
        address = _sN(r, 'address'),
        notes = _sN(r, 'notes'),
        memorizationLevelId = _iN(r, 'memorization_level_id'),
        revisionLevelId = _iN(r, 'revision_level_id'),
        memorizationLevel = _sN(r, 'memorization_level'),
        revisionLevel = _sN(r, 'revision_level'),
        initialSurahId = _iN(r, 'initial_surah_id'),
        initialAyah = _iN(r, 'initial_ayah'),
        groupId = _iN(r, 'group_id'),
        groupName = _sN(r, 'group_name'),
        lastSurahId = _iN(r, 'last_surah_id'),
        lastAyah = _iN(r, 'last_ayah');

  final int id;
  final String code, firstName, lastName, registrationDate;
  final StudentCategory category;
  final StudentStatus status;
  final String? dateOfBirth, phone, motherPhone, address, notes, memorizationLevel, revisionLevel, groupName;
  final int? memorizationLevelId, revisionLevelId, initialSurahId, initialAyah, groupId, lastSurahId, lastAyah;
  String get fullName => '$firstName $lastName';

  /// Current position = end of the latest non-voided memorization record, else the position she joined with.
  ({int surahId, int ayah})? get currentPosition {
    if (lastSurahId != null && lastAyah != null) return (surahId: lastSurahId!, ayah: lastAyah!);
    if (initialSurahId != null && initialAyah != null) return (surahId: initialSurahId!, ayah: initialAyah!);
    return null;
  }
}

class MembershipRow {
  MembershipRow.fromRow(DbRow r)
      : groupName = _s(r, 'group_name'),
        joinedOn = _s(r, 'joined_on'),
        leftOn = _sN(r, 'left_on');
  final String groupName, joinedOn;
  final String? leftOn;
}

class GroupRow {
  GroupRow.fromRow(DbRow r)
      : id = _i(r, 'id'),
        name = _s(r, 'name'),
        description = _sN(r, 'description'),
        memberCount = _i(r, 'member_count');
  final int id, memberCount;
  final String name;
  final String? description;
}

class MemberRow {
  MemberRow.fromRow(DbRow r)
      : id = _i(r, 'id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        joinedOn = _s(r, 'joined_on');
  final int id;
  final String code, firstName, lastName, joinedOn;
  final StudentCategory category;
  String get fullName => '$firstName $lastName';
}

class ScheduleItem {
  ScheduleItem.fromRow(DbRow r)
      : id = _i(r, 'id'),
        weekday = _i(r, 'weekday'),
        startMinutes = _i(r, 'start_minutes'),
        endMinutes = _i(r, 'end_minutes'),
        validFrom = _s(r, 'valid_from'),
        validTo = _sN(r, 'valid_to');
  final int id, weekday, startMinutes, endMinutes;
  final String validFrom;
  final String? validTo;
}

class SessionRow {
  SessionRow.fromRow(DbRow r)
      : id = _i(r, 'id'),
        date = _s(r, 'session_date'),
        startMinutes = _i(r, 'start_minutes'),
        endMinutes = _i(r, 'end_minutes'),
        status = _enum(SessionStatus.values, _sN(r, 'status'), SessionStatus.scheduled),
        groupId = _i(r, 'group_id'),
        groupName = _s(r, 'group_name'),
        rosterCount = _i(r, 'roster_count'),
        markedCount = _i(r, 'marked_count'),
        presentCount = _i(r, 'present_count');
  final int id, startMinutes, endMinutes, groupId, rosterCount, markedCount, presentCount;
  final String date, groupName;
  final SessionStatus status;
}

class SessionDetail {
  SessionDetail.fromRow(DbRow r)
      : id = _i(r, 'id'),
        date = _s(r, 'session_date'),
        startMinutes = _i(r, 'start_minutes'),
        endMinutes = _i(r, 'end_minutes'),
        status = _enum(SessionStatus.values, _sN(r, 'status'), SessionStatus.scheduled),
        notes = _sN(r, 'notes'),
        groupId = _i(r, 'group_id'),
        groupName = _s(r, 'group_name');
  final int id, startMinutes, endMinutes, groupId;
  final String date, groupName;
  final String? notes;
  final SessionStatus status;
}

class RosterEntry {
  RosterEntry.fromRow(DbRow r)
      : studentId = _i(r, 'student_id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        attendance = r['att_status'] == null ? null : _enum(AttendanceStatus.values, _sN(r, 'att_status'), AttendanceStatus.present),
        reasonCode = r['absence_reason_code'] == null ? null : _enum(AbsenceReason.values, _sN(r, 'absence_reason_code'), AbsenceReason.other),
        reason = _sN(r, 'reason'),
        teacherNotes = _sN(r, 'teacher_notes'),
        memorizationCount = _i(r, 'mem_count'),
        revisionCount = _i(r, 'rev_count');
  final int studentId, memorizationCount, revisionCount;
  final String code, firstName, lastName;
  final StudentCategory category;
  final AttendanceStatus? attendance;
  final AbsenceReason? reasonCode;
  final String? reason, teacherNotes;
  String get fullName => '$firstName $lastName';

  /// "Progress recorded" indicator: absent students need nothing; present ones need a record.
  bool get isDone => attendance != null && (attendance != AttendanceStatus.present || memorizationCount + revisionCount > 0);
}

class SurahInfo {
  SurahInfo.fromRow(DbRow r)
      : id = _i(r, 'id'),
        name = _s(r, 'name_ar'),
        ayahCount = _i(r, 'ayah_count');
  final int id, ayahCount;
  final String name;
}

class ProgressItem {
  ProgressItem.fromRow(DbRow r)
      : isMemorization = _s(r, 'kind') == 'memorization',
        id = _i(r, 'id'),
        date = _s(r, 'record_date'),
        sessionId = _i(r, 'session_id'),
        surah = _s(r, 'surah'),
        surahId = _i(r, 'surah_id'),
        startAyah = _i(r, 'start_ayah'),
        endAyah = _i(r, 'end_ayah'),
        ayahCount = _i(r, 'ayah_count'),
        juzFrom = _i(r, 'juz_from'),
        juzTo = _i(r, 'juz_to'),
        evaluation = _s(r, 'evaluation'),
        comments = _sN(r, 'teacher_comments'),
        voided = _i(r, 'voided') != 0;
  final bool isMemorization, voided;
  final int id, sessionId, surahId, startAyah, endAyah, ayahCount, juzFrom, juzTo;
  final String date, surah, evaluation;
  final String? comments;
  String get range => startAyah == endAyah ? '$surah ($startAyah)' : '$surah ($startAyah–$endAyah)';
  String get juzText => juzFrom == juzTo ? 'الجزء $juzFrom' : 'الجزآن $juzFrom–$juzTo';
}

class SessionProgressItem {
  SessionProgressItem.fromRow(DbRow r)
      : isMemorization = _s(r, 'kind') == 'memorization',
        id = _i(r, 'id'),
        surah = _s(r, 'surah'),
        startAyah = _i(r, 'start_ayah'),
        endAyah = _i(r, 'end_ayah'),
        ayahCount = _i(r, 'ayah_count'),
        evaluation = _s(r, 'evaluation'),
        comments = _sN(r, 'teacher_comments');
  final bool isMemorization;
  final int id, startAyah, endAyah, ayahCount;
  final String surah, evaluation;
  final String? comments;
  String get range => startAyah == endAyah ? '$surah ($startAyah)' : '$surah ($startAyah–$endAyah)';
}

class RecentProgress {
  RecentProgress.fromRow(DbRow r)
      : isMemorization = _s(r, 'kind') == 'memorization',
        date = _s(r, 'record_date'),
        student = _s(r, 'student'),
        studentId = _i(r, 'student_id'),
        surah = _s(r, 'surah'),
        startAyah = _i(r, 'start_ayah'),
        endAyah = _i(r, 'end_ayah'),
        evaluation = _s(r, 'evaluation');
  final bool isMemorization;
  final String date, student, surah, evaluation;
  final int studentId, startAyah, endAyah;
  String get range => startAyah == endAyah ? '$surah ($startAyah)' : '$surah ($startAyah–$endAyah)';
}

class LevelItem {
  LevelItem.fromRow(DbRow r)
      : id = _i(r, 'id'),
        name = _s(r, 'name'),
        sortOrder = _i(r, 'sort_order'),
        isDefault = _i(r, 'is_default') != 0,
        isActive = _i(r, 'is_active') != 0;
  final int id, sortOrder;
  final String name;
  final bool isDefault, isActive;
}

/// Distinct ayahs covered inside one juz (juz = 1..30).
class JuzCoverage {
  const JuzCoverage(this.juz, this.covered, this.total);
  final int juz, covered, total;
  double get fraction => total == 0 ? 0 : covered / total;
}

class MonthValue {
  MonthValue.fromRow(DbRow r, {String valueKey = 'ayahs'})
      : month = _s(r, 'month'),
        value = _i(r, valueKey);
  final String month;
  final int value;
}

class AttendanceCounts {
  const AttendanceCounts(this.present, this.absent, this.excused);
  AttendanceCounts.fromRow(DbRow r)
      : present = _i(r, 'present'),
        absent = _i(r, 'absent'),
        excused = _i(r, 'excused');
  final int present, absent, excused;
  int get total => present + absent + excused;
  int get absences => absent + excused;

  /// 0..1; null when nothing was recorded (so the UI shows "-" instead of a misleading 0%).
  double? get rate => total == 0 ? null : present / total;
}

class AbsenceStudentRow {
  AbsenceStudentRow.fromRow(DbRow r)
      : id = _i(r, 'id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        groupName = _sN(r, 'group_name'),
        counts = AttendanceCounts.fromRow(r);
  final int id;
  final String code, firstName, lastName;
  final String? groupName;
  final AttendanceCounts counts;
  String get fullName => '$firstName $lastName';
}

class AbsenceDetail {
  AbsenceDetail.fromRow(DbRow r)
      : date = _s(r, 'session_date'),
        startMinutes = _i(r, 'start_minutes'),
        studentId = _i(r, 'student_id'),
        code = _s(r, 'student_code'),
        name = '${_s(r, 'first_name')} ${_s(r, 'last_name')}',
        groupName = _s(r, 'group_name'),
        status = _enum(AttendanceStatus.values, _sN(r, 'status'), AttendanceStatus.absent),
        reasonCode = r['absence_reason_code'] == null ? null : _enum(AbsenceReason.values, _sN(r, 'absence_reason_code'), AbsenceReason.other),
        reason = _sN(r, 'reason'),
        notes = _sN(r, 'teacher_notes');
  final String date, code, name, groupName;
  final int startMinutes, studentId;
  final AttendanceStatus status;
  final AbsenceReason? reasonCode;
  final String? reason, notes;
}

class SessionPick {
  SessionPick.fromRow(DbRow r)
      : id = _i(r, 'id'),
        date = _s(r, 'session_date'),
        startMinutes = _i(r, 'start_minutes'),
        groupName = _s(r, 'group_name');
  final int id, startMinutes;
  final String date, groupName;
}

class PeriodRow {
  PeriodRow.fromRow(DbRow r)
      : periodId = _i(r, 'period_id'),
        studentId = _i(r, 'student_id'),
        code = _s(r, 'student_code'),
        firstName = _s(r, 'first_name'),
        lastName = _s(r, 'last_name'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        amountDue = _i(r, 'amount_due'),
        sessionsCovered = _i(r, 'sessions_covered'),
        status = _enum(PaymentStatus.values, _sN(r, 'status'), PaymentStatus.unpaid),
        paid = _i(r, 'paid');
  final int periodId, studentId, amountDue, sessionsCovered, paid;
  final String code, firstName, lastName;
  final StudentCategory category;
  final PaymentStatus status;
  String get fullName => '$firstName $lastName';
  int get remaining => amountDue - paid;
}

class MonthSummary {
  MonthSummary.fromRow(DbRow r)
      : expected = _i(r, 'expected'),
        collected = _i(r, 'collected'),
        paidCount = _i(r, 'paid_count'),
        partialCount = _i(r, 'partial_count'),
        unpaidCount = _i(r, 'unpaid_count');
  final int expected, collected, paidCount, partialCount, unpaidCount;
  int get outstanding => expected - collected;
}

class PeriodDetail {
  PeriodDetail.fromRow(DbRow r)
      : id = _i(r, 'id'),
        studentId = _i(r, 'student_id'),
        period = _s(r, 'period'),
        amountDue = _i(r, 'amount_due'),
        sessionsCovered = _i(r, 'sessions_covered'),
        status = _enum(PaymentStatus.values, _sN(r, 'status'), PaymentStatus.unpaid),
        paid = _i(r, 'paid'),
        coveredSoFar = _i(r, 'covered');
  final int id, studentId, amountDue, sessionsCovered, paid, coveredSoFar;
  final String period;
  final PaymentStatus status;
  int get remaining => amountDue - paid;
}

class PaymentRecord {
  PaymentRecord.fromRow(DbRow r)
      : id = _i(r, 'id'),
        period = _s(r, 'period'),
        amount = _i(r, 'amount'),
        paidOn = _s(r, 'paid_on'),
        status = _enum(PaymentStatus.values, _sN(r, 'status'), PaymentStatus.paid),
        method = _enum(PaymentMethod.values, _sN(r, 'method'), PaymentMethod.cash),
        coveredSessions = _i(r, 'covered_sessions'),
        receiptNo = _s(r, 'receipt_no'),
        notes = _sN(r, 'notes'),
        voided = _i(r, 'voided') != 0,
        voidReason = _sN(r, 'void_reason');
  final int id, amount, coveredSessions;
  final String period, paidOn, receiptNo;
  final PaymentStatus status;
  final PaymentMethod method;
  final String? notes, voidReason;
  final bool voided;
}

class PeriodSummary {
  PeriodSummary.fromRow(DbRow r)
      : period = _s(r, 'period'),
        amountDue = _i(r, 'amount_due'),
        status = _enum(PaymentStatus.values, _sN(r, 'status'), PaymentStatus.unpaid),
        paid = _i(r, 'paid');
  final String period;
  final int amountDue, paid;
  final PaymentStatus status;
}

class ReceiptData {
  ReceiptData.fromRow(DbRow r)
      : receiptNo = _s(r, 'receipt_no'),
        period = _s(r, 'period'),
        amount = _i(r, 'amount'),
        paidOn = _s(r, 'paid_on'),
        status = _enum(PaymentStatus.values, _sN(r, 'status'), PaymentStatus.paid),
        method = _enum(PaymentMethod.values, _sN(r, 'method'), PaymentMethod.cash),
        coveredSessions = _i(r, 'covered_sessions'),
        notes = _sN(r, 'notes'),
        studentCode = _s(r, 'student_code'),
        studentName = '${_s(r, 'first_name')} ${_s(r, 'last_name')}',
        teacherName = _s(r, 'teacher_name'),
        amountDue = _i(r, 'amount_due'),
        totalPaid = _i(r, 'total_paid');
  final String receiptNo, period, paidOn, studentCode, studentName, teacherName;
  final int amount, coveredSessions, amountDue, totalPaid;
  final PaymentStatus status;
  final PaymentMethod method;
  final String? notes;
  int get remaining => amountDue - totalPaid;
}

class UpcomingSession {
  UpcomingSession.fromRow(DbRow r)
      : id = _i(r, 'id'),
        date = _s(r, 'session_date'),
        startMinutes = _i(r, 'start_minutes'),
        endMinutes = _i(r, 'end_minutes'),
        groupName = _s(r, 'group_name');
  final int id, startMinutes, endMinutes;
  final String date, groupName;
}

class ActivityItem {
  ActivityItem.fromRow(DbRow r)
      : at = DateTime.fromMillisecondsSinceEpoch(_i(r, 'ts') * 1000),
        kind = _s(r, 'kind'),
        who = _s(r, 'who'),
        detail = _s(r, 'detail');
  final DateTime at;
  final String kind, who, detail;
}

class AttendanceTrendPoint {
  AttendanceTrendPoint.fromRow(DbRow r)
      : month = _s(r, 'month'),
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        present = _i(r, 'present'),
        total = _i(r, 'total');
  final String month;
  final StudentCategory category;
  final int present, total;
  double get rate => total == 0 ? 0 : present / total;
}

class MonthFigures {
  MonthFigures.fromRow(DbRow r)
      : memorizedAyahs = _i(r, 'memorized_ayahs'),
        revisedAyahs = _i(r, 'revised_ayahs'),
        completedSessions = _i(r, 'completed_sessions'),
        cancelledSessions = _i(r, 'cancelled_sessions'),
        activeStudents = _i(r, 'active_students');
  final int memorizedAyahs, revisedAyahs, completedSessions, cancelledSessions, activeStudents;
}

class GroupReportRow {
  GroupReportRow.fromRow(DbRow r)
      : code = _s(r, 'student_code'),
        name = '${_s(r, 'first_name')} ${_s(r, 'last_name')}',
        category = _enum(StudentCategory.values, _sN(r, 'category'), StudentCategory.woman),
        present = _i(r, 'present'),
        total = _i(r, 'total'),
        memorized = _i(r, 'memorized');
  final String code, name;
  final StudentCategory category;
  final int present, total, memorized;
}
