import '../../core/errors/app_exception.dart';
import '../../core/utils/iso_date.dart';
import '../../domain/validators.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';

class GroupsRepository {
  GroupsRepository(this._db);
  final Db _db;

  Stream<List<GroupRow>> watchGroups() =>
      _db.watch(Q.groupsList).map((rs) => rs.map(GroupRow.fromRow).toList());

  Stream<GroupRow?> watchGroup(int id) => _db.watch(Q.groupsList).map((rs) {
        final m = rs.where((r) => r['id'] == id);
        return m.isEmpty ? null : GroupRow.fromRow(m.first);
      });

  Future<GroupRow?> group(int id) async {
    final rs = await _db.rows(Q.groupById, [id]);
    if (rs.isEmpty) return null;
    return GroupRow.fromRow({...rs.first, 'member_count': 0});
  }

  Stream<List<MemberRow>> watchMembers(int groupId) =>
      _db.watch(Q.groupMembers, [groupId]).map((rs) => rs.map(MemberRow.fromRow).toList());

  Stream<List<ScheduleItem>> watchSchedules(int groupId) =>
      _db.watch(Q.groupSchedules, [groupId]).map((rs) => rs.map(ScheduleItem.fromRow).toList());

  Future<int> create(String name, String? description) async {
    final n = name.trim();
    if (n.isEmpty) throw const AppException('اسم الفوج مطلوب');
    try {
      return await _db.insert(Q.groupInsert, [n, _blankToNull(description)]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  Future<void> update(int id, String name, String? description) async {
    final n = name.trim();
    if (n.isEmpty) throw const AppException('اسم الفوج مطلوب');
    try {
      await _db.run(Q.groupUpdate, [n, _blankToNull(description), id]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  /// A group with active members cannot be archived: move them first, so nobody is left without a group.
  Future<void> archive(int id) async {
    final members = await _db.rows(Q.groupMembers, [id]);
    if (members.isNotEmpty) {
      throw AppException('الفوج يضم ${members.length} طالبة. انقلي الطالبات إلى فوج آخر أولاً');
    }
    await _db.run(Q.groupArchive, [id]);
  }

  Future<void> addSchedule({
    required int groupId,
    required int weekday,
    required int startMinutes,
    required int endMinutes,
    DateTime? validFrom,
  }) async {
    final error = Validators.timeRange(startMinutes, endMinutes);
    if (error != null) throw AppException(error);
    await _db.insert(Q.scheduleInsert, [groupId, weekday, startMinutes, endMinutes, IsoDate.fromDateTime(validFrom ?? DateTime.now())]);
  }

  Future<void> removeSchedule(int scheduleId) => _db.run(Q.scheduleDeactivate, [scheduleId, IsoDate.fromDateTime(DateTime.now())]);

  /// Moves a student to [groupId] (null = no group), keeping the dated membership history.
  Future<void> moveStudent(int studentId, int? groupId, {DateTime? on}) =>
      _db.tx(() => moveInTransaction(studentId, groupId, on: on));

  /// Same, for callers that already run inside a transaction.
  Future<void> moveInTransaction(int studentId, int? groupId, {DateTime? on}) async {
    final day = IsoDate.fromDateTime(on ?? DateTime.now());
    final open = await _db.rows(Q.membershipOpenGroup, [studentId]);
    final current = open.isEmpty ? null : (open.first['group_id'] as num?)?.toInt();
    if (current == groupId) return;
    if (current != null) await _db.run(Q.membershipClose, [studentId, day]);
    if (groupId != null) {
      // A same-day A -> B -> A bounce re-opens the earlier row instead of violating UNIQUE(student, group, joined_on).
      final reopened = await _db.run(Q.membershipReopen, [studentId, groupId, day]);
      if (reopened == 0) await _db.insert(Q.membershipInsert, [studentId, groupId, day]);
    }
  }

  static String? _blankToNull(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
}
