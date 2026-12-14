import '../../core/errors/app_exception.dart';
import '../../core/utils/iso_date.dart';
import '../../domain/enums.dart';
import '../../domain/validators.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';

/// Quran memorization + revision. Records are append-only: correct by voiding and adding a new one.
class ProgressRepository {
  ProgressRepository(this._db);
  final Db _db;

  List<SurahInfo>? _surahs;
  List<int>? _juzSizes;

  Future<List<SurahInfo>> surahs() async =>
      _surahs ??= (await _db.rows(Q.surahsAll)).map(SurahInfo.fromRow).toList(growable: false);

  Future<List<int>> _sizes() async {
    if (_juzSizes != null) return _juzSizes!;
    final rows = await _db.rows(Q.juzSizes);
    final sizes = List<int>.filled(31, 0);
    for (final r in rows) {
      sizes[(r['juz'] as num).toInt()] = (r['ayahs'] as num).toInt();
    }
    return _juzSizes = sizes;
  }

  /// Adds a record. [supersedes] links a correction to the record it replaces (which is voided).
  Future<void> addRecord({
    required bool memorization,
    required int studentId,
    required int sessionId,
    required DateTime date,
    required int surahId,
    required int? startAyah,
    required int? endAyah,
    required int evaluationLevelId,
    required int teacherId,
    String? comments,
    int? supersedes,
  }) async {
    final surah = (await surahs()).firstWhere((s) => s.id == surahId, orElse: () => throw const AppException('اختاري السورة'));
    final error = Validators.ayahRange(surahAyahCount: surah.ayahCount, start: startAyah, end: endAyah);
    if (error != null) throw AppException(error);
    try {
      await _db.insert(forTable(Q.progressInsert, memorization), [
        studentId, sessionId, IsoDate.fromDateTime(date), surahId, startAyah, endAyah,
        evaluationLevelId, (comments == null || comments.trim().isEmpty) ? null : comments.trim(), teacherId, supersedes,
      ]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  Future<void> voidRecord({required bool memorization, required int id, String? reason}) =>
      _db.run(forTable(Q.progressVoid, memorization), [id, (reason == null || reason.trim().isEmpty) ? 'تصحيح إدخال' : reason.trim()]);

  Stream<List<ProgressItem>> watchStudentHistory(int studentId) =>
      _db.watch(Q.studentProgressHistory, [studentId]).map((rs) => rs.map(ProgressItem.fromRow).toList());

  Future<List<ProgressItem>> studentHistory(int studentId) async =>
      (await _db.rows(Q.studentProgressHistory, [studentId])).map(ProgressItem.fromRow).toList();

  Stream<List<SessionProgressItem>> watchSessionStudent(int sessionId, int studentId) => _db
      .watch(Q.sessionStudentProgress, [sessionId, studentId])
      .map((rs) => rs.map(SessionProgressItem.fromRow).toList());

  Stream<List<RecentProgress>> watchRecent({String kind = 'all', int limit = 40}) =>
      _db.watch(Q.recentProgress, [kind, limit]).map((rs) => rs.map(RecentProgress.fromRow).toList());

  /// Distinct ayahs covered per juz (overlapping records are counted once).
  Future<List<JuzCoverage>> juzCoverage(int studentId, {required bool memorization}) async {
    final sizes = await _sizes();
    final covered = {
      for (final r in await _db.rows(forTable(Q.juzCoverage, memorization), [studentId])) (r['juz'] as num).toInt(): (r['ayahs'] as num).toInt(),
    };
    return [for (var j = 1; j <= 30; j++) JuzCoverage(j, covered[j] ?? 0, sizes[j])];
  }

  Stream<List<MonthValue>> watchMonthly({required bool memorization, int? studentId, int months = 6}) {
    final now = DateTime.now();
    final from = IsoDate.fromDateTime(DateTime(now.year, now.month - (months - 1), 1));
    return _db.watch(forTable(Q.monthlyProgress, memorization), [studentId, from]).map((rs) => rs.map(MonthValue.fromRow).toList());
  }

  // ---- customisable levels
  Stream<List<LevelItem>> watchLevels(LevelKind kind) =>
      _db.watch(Q.levelsByKind, [kind.name]).map((rs) => rs.map(LevelItem.fromRow).toList());

  Future<List<LevelItem>> levels(LevelKind kind, {bool activeOnly = true}) async {
    final all = (await _db.rows(Q.levelsByKind, [kind.name])).map(LevelItem.fromRow).toList();
    return activeOnly ? all.where((l) => l.isActive).toList() : all;
  }

  Future<void> addLevel(LevelKind kind, String name) async {
    if (name.trim().isEmpty) throw const AppException('اسم المستوى مطلوب');
    try {
      await _db.insert(Q.levelInsert, [kind.name, name.trim()]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  Future<void> renameLevel(int id, String name) async {
    if (name.trim().isEmpty) throw const AppException('اسم المستوى مطلوب');
    try {
      await _db.run(Q.levelRename, [id, name.trim()]);
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  /// Levels are deactivated, never deleted: old records keep pointing at them.
  Future<void> setLevelActive(int id, bool active) => _db.run(Q.levelSetActive, [id, active ? 1 : 0]);
}
