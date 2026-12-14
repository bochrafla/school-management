import '../../core/errors/app_exception.dart';
import '../../core/utils/digits.dart';
import '../../domain/enums.dart';
import '../../domain/validators.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';
import 'groups_repository.dart';

class StudentsRepository {
  StudentsRepository(this._db, this._groups);
  final Db _db;
  final GroupsRepository _groups;

  Stream<List<StudentRow>> watchList(StudentFilter f) => _db
      .watch(Q.studentsList, [f.category?.name, f.status, f.groupId, Digits.toLatin(f.search.trim())])
      .map((rs) => rs.map(StudentRow.fromRow).toList());

  Future<List<StudentRow>> list(StudentFilter f) async =>
      (await _db.rows(Q.studentsList, [f.category?.name, f.status, f.groupId, Digits.toLatin(f.search.trim())]))
          .map(StudentRow.fromRow)
          .toList();

  Stream<StudentDetail?> watchDetail(int id) =>
      _db.watch(Q.studentById, [id]).map((rs) => rs.isEmpty ? null : StudentDetail.fromRow(rs.first));

  Future<StudentDetail?> detail(int id) async {
    final rs = await _db.rows(Q.studentById, [id]);
    return rs.isEmpty ? null : StudentDetail.fromRow(rs.first);
  }

  Stream<List<MembershipRow>> watchMemberships(int id) =>
      _db.watch(Q.studentMemberships, [id]).map((rs) => rs.map(MembershipRow.fromRow).toList());

  /// Creates the student with an automatic unique code (OK-W-0001 for women, OK-C-0001 for children).
  Future<int> create(StudentInput input) async {
    _requireValid(input);
    try {
      return await _db.tx(() async {
        final next = await _db.rows(Q.nextStudentNumber, [input.category.name]);
        final n = (next.first['n'] as num).toInt();
        final prefix = input.category == StudentCategory.child ? 'OK-C-' : 'OK-W-';
        final code = '$prefix${n.toString().padLeft(4, '0')}';
        final id = await _db.insert(Q.studentInsert, [code, ..._fields(input)]);
        if (input.groupId != null) await _groups.moveInTransaction(id, input.groupId);
        return id;
      });
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  Future<void> update(int id, StudentInput input) async {
    _requireValid(input);
    try {
      await _db.tx(() async {
        await _db.run(Q.studentUpdate, [..._fields(input), id]); // 13 fields + id = ?1..?14
        await _groups.moveInTransaction(id, input.groupId);
      });
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  /// Archive = inactive + leaves her group (history kept). Nothing is ever deleted.
  Future<void> archive(int id) => _db.tx(() async {
        await _db.run(Q.studentArchive, [id]);
        await _groups.moveInTransaction(id, null);
      });

  Future<void> restore(int id, {int? groupId}) => _db.tx(() async {
        await _db.run(Q.studentRestore, [id]);
        if (groupId != null) await _groups.moveInTransaction(id, groupId);
      });

  void _requireValid(StudentInput input) {
    final errors = input.validate(DateTime.now());
    if (errors.isNotEmpty) throw AppException(errors.values.first);
  }

  // Order matches Q.studentInsert after the code: first, last, dob, registration, category, phone,
  // mother phone, address, memorization level, revision level, initial surah, initial ayah, notes.
  List<Object?> _fields(StudentInput i) => [
        i.firstName.trim(),
        i.lastName.trim(),
        _n(i.dateOfBirth),
        i.registrationDate,
        i.category.name,
        _phone(i.phone),
        _phone(i.motherPhone),
        _n(i.address),
        i.memorizationLevelId,
        i.revisionLevelId,
        i.initialSurahId,
        i.initialAyah,
        _n(i.notes),
      ];

  static String? _n(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
  static String? _phone(String? v) {
    final p = Validators.normalizePhone(v ?? '');
    return p.isEmpty ? null : p;
  }

}
