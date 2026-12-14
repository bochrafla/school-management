// Runs the school's business rules against the REAL Drift-created schema (in-memory SQLite).
// Mirrors tool/verify_schema.py, which checks the same rules on the reference DDL.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omar_quran_school/data/database/app_database.dart';
import 'package:omar_quran_school/data/repositories/dashboard_repository.dart';
import 'package:omar_quran_school/data/repositories/teachers_repository.dart';

Matcher failsWith(String text) => throwsA(predicate((Object e) => e.toString().contains(text)));

void main() {
  late AppDatabase db;

  Future<int> count(String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS c FROM $table').getSingle()).read<int>('c');
  Future<String> value(String sql) async =>
      (await db.customSelect(sql).getSingle()).data.values.first.toString();
  Future<void> run(String sql, [List<Object?> args = const []]) => db.customStatement(sql, args);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await run("INSERT INTO teachers (full_name, pin_hash, pin_salt, pin_iterations) VALUES ('إكرام','h','s',1)");
    await run("INSERT INTO learning_groups (name) VALUES ('الفوج الأول')");
    await run("INSERT INTO students (student_code, first_name, last_name, registration_date, category) VALUES ('OK-W-0001','سارة','بن علي','2026-09-01','woman')");
    await run("INSERT INTO students (student_code, first_name, last_name, registration_date, category) VALUES ('OK-C-0001','مريم','حمدي','2026-09-01','child')");
    await run("INSERT INTO sessions (group_id, session_date, start_minutes, end_minutes) VALUES (1,'2026-12-04',480,720)");
    await run('INSERT INTO session_students (session_id, student_id) VALUES (1,1)');
    await run('INSERT INTO session_students (session_id, student_id) VALUES (1,2)');
  });
  tearDown(() => db.close());

  group('first-run seed', () {
    test('Quran structure: 114 surahs, 6236 ayahs, 30 juz, one juz per ayah', () async {
      expect(await count('quran_surahs'), 114);
      expect(await count('quran_ayahs'), 6236);
      expect(await count('quran_juz'), 30);
      expect(await count('quran_juz_ayahs'), 6236);
      expect(await value('SELECT juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id = j.ayah_id WHERE surah_id = 2 AND ayah_number = 142'), '2');
      expect(await value('SELECT juz_id FROM quran_juz_ayahs j JOIN quran_ayahs a ON a.id = j.ayah_id WHERE surah_id = 114 AND ayah_number = 6'), '30');
    });

    test('default levels and settings (500 DZD, 4 sessions); no fake people', () async {
      expect(await count('progress_levels'), 8);
      expect(await value("SELECT value FROM app_settings WHERE key = 'subscription_fee_dzd'"), '500');
      expect(await value("SELECT value FROM app_settings WHERE key = 'sessions_per_subscription'"), '4');
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      expect((await fresh.customSelect('SELECT COUNT(*) AS c FROM students').getSingle()).read<int>('c'), 0);
    });
  });

  group('students, sessions, attendance', () {
    test('student history is never hard-deleted', () async {
      await expectLater(run('DELETE FROM students WHERE id = 1'), failsWith('history is preserved'));
    });

    test('only one open group membership per student; history kept after a move', () async {
      await run("INSERT INTO group_memberships (student_id, group_id, joined_on) VALUES (1,1,'2026-09-01')");
      await expectLater(run("INSERT INTO group_memberships (student_id, group_id, joined_on) VALUES (1,1,'2026-10-01')"), failsWith('UNIQUE'));
      await run("UPDATE group_memberships SET left_on = '2026-11-30' WHERE id = 1");
      await run("INSERT INTO group_memberships (student_id, group_id, joined_on) VALUES (1,1,'2026-12-01')");
      expect(await count('group_memberships'), 2);
    });

    test('attendance is unique per student per session', () async {
      await run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,1,'present','woman')");
      await expectLater(run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,1,'absent','woman')"), failsWith('UNIQUE'));
    });

    test('a session cannot be completed before every student has attendance', () async {
      await expectLater(run("UPDATE sessions SET status = 'completed' WHERE id = 1"), failsWith('attendance must be recorded'));
      await run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,1,'present','woman')");
      await run("INSERT INTO attendance (session_id, student_id, status, student_category, absence_reason_code) VALUES (1,2,'excused','child','illness')");
      await run("UPDATE sessions SET status = 'completed' WHERE id = 1");
      expect(await value('SELECT status FROM sessions WHERE id = 1'), 'completed');
    });
  });

  group('Quran progress', () {
    const insert = 'INSERT INTO memorization_records (student_id, session_id, record_date, surah_id, start_ayah, end_ayah, ayah_count, juz_from, juz_to, evaluation_level_id, recorded_by) '
        "VALUES (1,1,'2026-12-04',?,?,?,?,?,?,4,1)";

    test('every record must reference a valid surah + ayah', () async {
      await expectLater(run(insert, [1, 1, 8, 8, 1, 1]), failsWith('FOREIGN KEY')); // Al-Fatiha has 7
      await run(insert, [2, 141, 143, 3, 1, 2]);
      expect(await count('memorization_records'), 1);
    });

    test('append-only: no overwrite, no delete; voiding is allowed', () async {
      await run(insert, [2, 1, 5, 5, 1, 1]);
      await expectLater(run('UPDATE memorization_records SET end_ayah = 9, ayah_count = 9 WHERE id = 1'), failsWith('append-only'));
      await expectLater(run('DELETE FROM memorization_records WHERE id = 1'), failsWith('history is preserved'));
      await run("UPDATE memorization_records SET voided_at = 1, void_reason = 'خطأ' WHERE id = 1");
      expect(await count('memorization_records'), 1);
    });
  });

  group('payments', () {
    const pay = 'INSERT INTO payments (subscription_period_id, student_id, period, amount, paid_on, status, method, covered_sessions, receipt_no, idempotency_key, confirmed_by) '
        "VALUES (1,1,'2026-12',?,'2026-12-04',?,'cash',?,?,?,1)";

    setUp(() => run("INSERT INTO subscription_periods (student_id, period, amount_due) VALUES (1,'2026-12',500)"));

    test('partial -> paid; over-payment and double-tap are rejected', () async {
      await run(pay, [300, 'partial', 2, 'R1', 'k1']);
      expect(await value('SELECT status FROM subscription_periods WHERE id = 1'), 'partial');
      await expectLater(run(pay, [200, 'paid', 4, 'R2', 'k1']), failsWith('UNIQUE')); // same idempotency key
      await run(pay, [200, 'paid', 4, 'R2', 'k2']);
      expect(await value('SELECT status FROM subscription_periods WHERE id = 1'), 'paid');
      await expectLater(run(pay, [500, 'paid', 4, 'R3', 'k3']), failsWith('exceeds'));
    });

    test('an absence NEVER changes payment status', () async {
      await run(pay, [500, 'paid', 4, 'R1', 'k1']);
      await run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,1,'absent','woman')");
      expect(await value('SELECT status FROM subscription_periods WHERE id = 1'), 'paid');
    });
  });

  group('dashboard', () {
    test('all figures come from the database (empty DB -> zeros; then real counts)', () async {
      final fresh = AppDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      final empty = await DashboardRepository(fresh).watchStats(DateTime(2026, 12, 4)).first;
      expect([empty.totalStudents, empty.sessionsToday, empty.monthlyIncomeDzd, empty.absencesTotal], [0, 0, 0, 0]);

      await run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,1,'absent','woman')");
      await run("INSERT INTO attendance (session_id, student_id, status, student_category) VALUES (1,2,'excused','child')");
      final s = await DashboardRepository(db).watchStats(DateTime(2026, 12, 4)).first;
      expect(s.totalStudents, 2);
      expect(s.totalWomen, 1);
      expect(s.totalChildren, 1);
      expect(s.sessionsToday, 1);
      expect([s.absencesTotal, s.absencesWomen, s.absencesChildren], [2, 1, 1]);
      expect(s.unpaidSubscriptions, 2); // nobody has paid yet
    });
  });

  group('teacher account', () {
    test('PIN is hashed, verified, and locked out after 5 failures', () async {
      final repo = TeachersRepository(db);
      final teacher = await repo.createTeacher(fullName: 'إكرام', pin: '2468', iterations: 1000);
      expect(teacher.pinHash, isNot(contains('2468')));
      expect((await repo.verifyPin(teacher.id, '2468')).ok, isTrue);

      PinCheck last = await repo.verifyPin(teacher.id, '0000');
      expect(last.ok, isFalse);
      for (var i = 0; i < 4; i++) {
        last = await repo.verifyPin(teacher.id, '0000');
      }
      expect(last.isLocked, isTrue);
      expect((await repo.verifyPin(teacher.id, '2468')).isLocked, isTrue, reason: 'even the right PIN waits while locked');
    });
  });
}
