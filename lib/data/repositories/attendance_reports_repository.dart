import '../../core/utils/iso_date.dart';
import '../../domain/enums.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';

/// Attendance / absence statistics for children and women, always reported separately.
class AttendanceReportsRepository {
  AttendanceReportsRepository(this._db);
  final Db _db;

  static String _from(DateTime month) => IsoDate.firstOfMonth(month);
  static String _to(DateTime month) => IsoDate.firstOfNextMonth(month);

  /// Present / absent / excused counts per category for the month.
  Stream<Map<StudentCategory, AttendanceCounts>> watchSummary(DateTime month, {int? groupId}) =>
      _db.watch(Q.attendanceSummary, [_from(month), _to(month), groupId]).map(_toMap);

  Future<Map<StudentCategory, AttendanceCounts>> summary(DateTime month, {int? groupId}) async =>
      _toMap(await _db.rows(Q.attendanceSummary, [_from(month), _to(month), groupId]));

  Map<StudentCategory, AttendanceCounts> _toMap(List<DbRow> rows) => {
        for (final c in StudentCategory.values) c: const AttendanceCounts(0, 0, 0),
        for (final r in rows) StudentCategory.values.byName(r['category'] as String): AttendanceCounts.fromRow(r),
      };

  /// One row per student with at least one recorded session in the month.
  Stream<List<AbsenceStudentRow>> watchPerStudent(StudentCategory category, DateTime month, {int? groupId}) => _db
      .watch(Q.attendanceByStudent, [category.name, _from(month), _to(month), groupId])
      .map((rs) => rs.map(AbsenceStudentRow.fromRow).toList());

  Future<List<AbsenceStudentRow>> perStudent(StudentCategory category, DateTime month, {int? groupId}) async =>
      (await _db.rows(Q.attendanceByStudent, [category.name, _from(month), _to(month), groupId])).map(AbsenceStudentRow.fromRow).toList();

  /// [kind]: 'all' | 'justified' | 'unjustified'.
  Stream<List<AbsenceDetail>> watchDetails(StudentCategory category, DateTime month,
          {int? groupId, int? sessionId, String kind = 'all'}) =>
      _db
          .watch(Q.absenceDetails, [category.name, _from(month), _to(month), groupId, sessionId, kind])
          .map((rs) => rs.map(AbsenceDetail.fromRow).toList());

  Future<List<AbsenceDetail>> details(StudentCategory category, DateTime month,
          {int? groupId, int? sessionId, String kind = 'all'}) async =>
      (await _db.rows(Q.absenceDetails, [category.name, _from(month), _to(month), groupId, sessionId, kind])).map(AbsenceDetail.fromRow).toList();

  Future<List<SessionPick>> sessions(StudentCategory category, DateTime month) async =>
      (await _db.rows(Q.sessionsWithCategory, [category.name, _from(month), _to(month)])).map(SessionPick.fromRow).toList();

  Stream<AttendanceCounts> watchStudent(int studentId, {DateTime? from, DateTime? toExclusive}) => _db
      .watch(Q.studentAttendanceStats, [studentId, IsoDate.fromDateTime(from ?? DateTime(2000)), IsoDate.fromDateTime(toExclusive ?? DateTime(2100))])
      .map((rs) => AttendanceCounts.fromRow(rs.first));

  Future<AttendanceCounts> student(int studentId, {DateTime? from, DateTime? toExclusive}) async => AttendanceCounts.fromRow(
      (await _db.rows(Q.studentAttendanceStats, [studentId, IsoDate.fromDateTime(from ?? DateTime(2000)), IsoDate.fromDateTime(toExclusive ?? DateTime(2100))])).first);
}
