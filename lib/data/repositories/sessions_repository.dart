import '../../core/errors/app_exception.dart';
import '../../core/utils/iso_date.dart';
import '../../domain/enums.dart';
import '../../domain/schedule_generator.dart';
import '../../domain/validators.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';

/// Sessions, rosters and attendance. Attendance never touches billing (separate tables, no triggers between them).
class SessionsRepository {
  SessionsRepository(this._db);
  final Db _db;

  Stream<List<SessionRow>> watchRange(DateTime from, DateTime toExclusive, {int? groupId, SessionStatus? status}) => _db
      .watch(Q.sessionsRange, [IsoDate.fromDateTime(from), IsoDate.fromDateTime(toExclusive), groupId, status?.name])
      .map((rs) => rs.map(SessionRow.fromRow).toList());

  Stream<SessionDetail?> watchSession(int id) =>
      _db.watch(Q.sessionById, [id]).map((rs) => rs.isEmpty ? null : SessionDetail.fromRow(rs.first));

  Stream<List<RosterEntry>> watchRoster(int sessionId) =>
      _db.watch(Q.rosterList, [sessionId]).map((rs) => rs.map(RosterEntry.fromRow).toList());

  /// Creates a one-off session and snapshots the group's members on that date as its roster.
  Future<int> create({
    required int groupId,
    required DateTime date,
    required int startMinutes,
    required int endMinutes,
    int? createdBy,
    String? notes,
  }) async {
    final error = Validators.timeRange(startMinutes, endMinutes);
    if (error != null) throw AppException(error);
    try {
      return await _db.tx(() async {
        final id = await _db.insert(Q.sessionInsert, [groupId, null, IsoDate.fromDateTime(date), startMinutes, endMinutes, createdBy, notes]);
        await _db.run(Q.rosterSync, [id]);
        return id;
      });
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  /// Materialises the groups' weekly schedules for [from] .. [toExclusive]. Safe to call any number of times:
  /// existing (or cancelled) sessions are left alone thanks to UNIQUE(group, date, start). Returns how many were created.
  Future<int> generateRecurring(DateTime from, DateTime toExclusive, {int? createdBy}) async {
    final rules = [
      for (final r in await _db.rows(Q.schedulesForGeneration))
        ScheduleRule(
          id: (r['id'] as num).toInt(),
          groupId: (r['group_id'] as num).toInt(),
          weekday: (r['weekday'] as num).toInt(),
          startMinutes: (r['start_minutes'] as num).toInt(),
          endMinutes: (r['end_minutes'] as num).toInt(),
          validFrom: r['valid_from'] as String,
          validTo: r['valid_to'] as String?,
        ),
    ];
    if (rules.isEmpty) return 0;
    final planned = ScheduleGenerator.plan(rules, from, toExclusive);
    return _db.tx(() async {
      var created = 0;
      for (final p in planned) {
        created += await _db.run(Q.sessionInsertIgnore, [p.groupId, p.scheduleId, p.date, p.startMinutes, p.endMinutes, createdBy, null]);
      }
      if (created > 0) await _db.run(Q.rosterSyncRange, [IsoDate.fromDateTime(from), IsoDate.fromDateTime(toExclusive)]);
      return created;
    });
  }

  /// Adds group members who joined after the roster was created (never removes anyone).
  Future<void> syncRoster(int sessionId) => _db.run(Q.rosterSync, [sessionId]);

  Future<void> addToRoster(int sessionId, int studentId) => _db.run(Q.rosterAdd, [sessionId, studentId]);

  Future<void> removeFromRoster(int sessionId, int studentId) async {
    try {
      await _db.run(Q.rosterRemove, [sessionId, studentId]);
    } catch (_) {
      throw const AppException('لا يمكن حذف طالبة سُجّل لها حضور أو حفظ في هذه الحصة');
    }
  }

  /// Insert-or-update the attendance of one student. Present clears any absence reason.
  Future<void> setAttendance({
    required int sessionId,
    required int studentId,
    required AttendanceStatus status,
    int? recordedBy,
    AbsenceReason? reasonCode,
    String? reason,
    String? teacherNotes,
  }) async {
    final isPresent = status == AttendanceStatus.present;
    await _db.tx(() async {
      await _db.run(Q.attendanceUpsert, [
        sessionId,
        studentId,
        status.name,
        isPresent ? null : reasonCode?.name,
        isPresent ? null : _blank(reason),
        _blank(teacherNotes),
        recordedBy,
      ]);
      await _db.run(Q.sessionStartIfScheduled, [sessionId]);
    });
  }

  /// Marks every still-unmarked student present (the common case), keeping existing marks.
  Future<void> markAllPresent(int sessionId, {int? recordedBy}) => _db.tx(() async {
        await _db.run(Q.attendanceMarkAllPresent, [sessionId, recordedBy]);
        await _db.run(Q.sessionStartIfScheduled, [sessionId]);
      });

  /// Fails with a clear message if some rostered student has no attendance yet (enforced by a DB trigger).
  Future<void> complete(int sessionId) => _setStatus(sessionId, SessionStatus.completed);
  Future<void> reopen(int sessionId) => _setStatus(sessionId, SessionStatus.inProgress);
  Future<void> cancel(int sessionId) => _setStatus(sessionId, SessionStatus.cancelled);

  Future<void> _setStatus(int id, SessionStatus s) async {
    try {
      await _db.run(Q.sessionSetStatus, [id, s.name]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  static String? _blank(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
}
