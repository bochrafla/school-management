// End-to-end tests of the repositories on a REAL in-memory SQLite database created by Drift.
// They mirror tool/verify_queries.py (which checks the same SQL on the reference schema).
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omar_quran_school/core/errors/app_exception.dart';
import 'package:omar_quran_school/core/services/excel_exporter.dart';
import 'package:omar_quran_school/core/services/pdf_exporter.dart';
import 'package:omar_quran_school/core/utils/iso_date.dart';
import 'package:omar_quran_school/data/database/app_database.dart';
import 'package:omar_quran_school/data/db_helpers.dart';
import 'package:omar_quran_school/data/models.dart';
import 'package:omar_quran_school/data/repositories/attendance_reports_repository.dart';
import 'package:omar_quran_school/data/repositories/groups_repository.dart';
import 'package:omar_quran_school/data/repositories/payments_repository.dart';
import 'package:omar_quran_school/data/repositories/progress_repository.dart';
import 'package:omar_quran_school/data/repositories/reports_repository.dart';
import 'package:omar_quran_school/data/repositories/sessions_repository.dart';
import 'package:omar_quran_school/data/repositories/settings_repository.dart';
import 'package:omar_quran_school/data/repositories/students_repository.dart';
import 'package:omar_quran_school/domain/enums.dart';
import 'package:omar_quran_school/domain/validators.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late Db db;
  late GroupsRepository groups;
  late StudentsRepository students;
  late SessionsRepository sessions;
  late ProgressRepository progress;
  late PaymentsRepository payments;
  late AttendanceReportsRepository attendance;
  late ReportsRepository reports;

  final today = DateTime.now();
  final todayIso = IsoDate.fromDateTime(today);
  final thisMonth = DateTime(today.year, today.month, 1);

  StudentInput woman(String first, {int? groupId}) => StudentInput(
      firstName: first, lastName: 'بن علي', category: StudentCategory.woman, registrationDate: '2020-01-01', phone: '0550123456', groupId: groupId);
  StudentInput child(String first, {int? groupId}) => StudentInput(
      firstName: first,
      lastName: 'قاسم',
      category: StudentCategory.child,
      registrationDate: '2020-01-01',
      dateOfBirth: '${today.year - 10}-05-01',
      motherPhone: '0661000000',
      groupId: groupId);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    db = Db(database);
    final settings = SettingsRepository(database);
    groups = GroupsRepository(db);
    students = StudentsRepository(db, groups);
    sessions = SessionsRepository(db);
    progress = ProgressRepository(db);
    payments = PaymentsRepository(db, settings);
    attendance = AttendanceReportsRepository(db);
    reports = ReportsRepository(db, students, progress, attendance, payments, settings);
    await database.customStatement("INSERT INTO teachers (full_name, pin_hash, pin_salt, pin_iterations) VALUES ('إكرام','h','s',1)");
  });
  tearDown(() => database.close());

  group('students & groups', () {
    test('automatic unique codes per category; validation errors are Arabic AppExceptions', () async {
      final w = await students.create(woman('سارة'));
      final c = await students.create(child('آية'));
      final w2 = await students.create(woman('مريم'));
      expect((await students.detail(w))!.code, 'OK-W-0001');
      expect((await students.detail(c))!.code, 'OK-C-0001');
      expect((await students.detail(w2))!.code, 'OK-W-0002');
      await expectLater(students.create(const StudentInput(firstName: '', lastName: 'x', category: StudentCategory.woman, registrationDate: '2020-01-01')), throwsA(isA<AppException>()));
      await expectLater(students.create(StudentInput(firstName: 'a', lastName: 'b', category: StudentCategory.child, registrationDate: '2020-01-01', dateOfBirth: '${today.year - 10}-01-01')), throwsA(isA<AppException>()),
          reason: 'a child needs her mother\'s phone');
    });

    test('moving between groups keeps the dated history; archiving never deletes', () async {
      final g1 = await groups.create('الفوج الأول', null);
      final g2 = await groups.create('الفوج الثاني', 'مساءً');
      await expectLater(groups.create('الفوج الأول', null), throwsA(isA<AppException>()));
      final id = await students.create(woman('سارة', groupId: g1));
      await groups.moveStudent(id, g2);
      await groups.moveStudent(id, g1); // same-day bounce must not violate uniqueness
      expect((await students.detail(id))!.groupId, g1);
      expect((await db.rows('SELECT COUNT(*) AS n FROM group_memberships WHERE student_id = ?1', [id])).first['n'], 3);

      await expectLater(groups.archive(g1), throwsA(isA<AppException>()), reason: 'group still has a member');
      await students.archive(id);
      final archived = (await students.detail(id))!;
      expect(archived.status, StudentStatus.inactive);
      expect(archived.groupId, isNull);
      expect((await students.list(const StudentFilter(status: 'inactive'))).map((s) => s.id), [id]);
      await students.restore(id);
      expect((await students.detail(id))!.status, StudentStatus.active);
    });

    test('search, category and group filters', () async {
      final g = await groups.create('ف', null);
      await students.create(woman('سارة', groupId: g));
      await students.create(child('آية'));
      expect((await students.list(const StudentFilter(category: StudentCategory.child))).length, 1);
      expect((await students.list(StudentFilter(groupId: g))).length, 1);
      expect((await students.list(const StudentFilter(search: 'سارة'))).length, 1);
      expect((await students.list(const StudentFilter(search: '٠٦٦١'))).length, 1, reason: 'Arabic-Indic digits match the stored latin phone');
    });
  });

  group('sessions & attendance', () {
    Future<(int group, int session, int s1, int s2)> setup() async {
      final g = await groups.create('الفوج الأول', null);
      final a = await students.create(woman('سارة', groupId: g));
      final b = await students.create(child('آية', groupId: g));
      final s = await sessions.create(groupId: g, date: today, startMinutes: 480, endMinutes: 720, createdBy: 1);
      return (g, s, a, b);
    }

    test('roster = group members; attendance upserts; completing needs everyone marked', () async {
      final (_, s, a, b) = await setup();
      expect((await db.rows('SELECT COUNT(*) AS n FROM session_students WHERE session_id = ?1', [s])).first['n'], 2);
      await sessions.setAttendance(sessionId: s, studentId: a, status: AttendanceStatus.present, recordedBy: 1);
      await expectLater(sessions.complete(s), throwsA(isA<AppException>()));
      await sessions.setAttendance(sessionId: s, studentId: b, status: AttendanceStatus.absent, reasonCode: AbsenceReason.illness, reason: 'زكام', recordedBy: 1);
      await sessions.setAttendance(sessionId: s, studentId: b, status: AttendanceStatus.excused, reasonCode: AbsenceReason.illness, recordedBy: 1);
      expect((await db.rows('SELECT COUNT(*) AS n FROM attendance WHERE session_id = ?1', [s])).first['n'], 2, reason: 'one record per student per session');
      await sessions.complete(s);
      expect((await db.rows(r"SELECT status FROM sessions WHERE id = ?1", [s])).first['status'], 'completed');
    });

    test('weekly schedule generates sessions once; attendance never touches payments', () async {
      final g = await groups.create('ف', null);
      final a = await students.create(woman('سارة', groupId: g));
      await groups.addSchedule(groupId: g, weekday: DateTime.friday, startMinutes: 480, endMinutes: 720, validFrom: DateTime(2026, 9, 1));
      final first = await sessions.generateRecurring(DateTime(2026, 12, 1), DateTime(2027, 1, 1));
      expect(first, 4); // Fridays: 4, 11, 18, 25
      expect(await sessions.generateRecurring(DateTime(2026, 12, 1), DateTime(2027, 1, 1)), 0);

      await payments.ensureMonth(thisMonth);
      final period = (await payments.monthRows(thisMonth)).first;
      final s = await sessions.create(groupId: g, date: today, startMinutes: 900, endMinutes: 960);
      await sessions.setAttendance(sessionId: s, studentId: a, status: AttendanceStatus.absent);
      expect((await payments.period(period.periodId))!.status, PaymentStatus.unpaid);
    });

    test('women / children statistics are separate', () async {
      final (_, s, a, b) = await setup();
      await sessions.setAttendance(sessionId: s, studentId: a, status: AttendanceStatus.absent);
      await sessions.setAttendance(sessionId: s, studentId: b, status: AttendanceStatus.present);
      final m = await attendance.summary(thisMonth);
      expect(m[StudentCategory.woman]!.absent, 1);
      expect(m[StudentCategory.child]!.present, 1);
      expect(m[StudentCategory.woman]!.rate, 0.0);
      expect(m[StudentCategory.child]!.rate, 1.0);
      expect((await attendance.details(StudentCategory.woman, thisMonth)).length, 1);
      expect((await attendance.details(StudentCategory.child, thisMonth)).length, 0);
    });
  });

  group('Quran progress', () {
    Future<(int session, int student)> setup() async {
      final g = await groups.create('ف', null);
      final a = await students.create(woman('سارة', groupId: g));
      final s = await sessions.create(groupId: g, date: today, startMinutes: 480, endMinutes: 720);
      return (s, a);
    }

    Future<void> add(int session, int student, {required int surah, required int from, required int to, bool memorization = true}) =>
        progress.addRecord(memorization: memorization, studentId: student, sessionId: session, date: today, surahId: surah, startAyah: from, endAyah: to, evaluationLevelId: 1, teacherId: 1);

    test('valid ranges are stored with count + juz; invalid ones are rejected', () async {
      final (s, a) = await setup();
      await add(s, a, surah: 2, from: 141, to: 143); // crosses juz 1 -> 2
      final h = (await progress.studentHistory(a)).single;
      expect((h.ayahCount, h.juzFrom, h.juzTo), (3, 1, 2));
      await expectLater(add(s, a, surah: 1, from: 1, to: 8), throwsA(isA<AppException>()), reason: 'Al-Fatiha has 7 ayahs');
      await expectLater(add(s, a, surah: 2, from: 10, to: 5), throwsA(isA<AppException>()));
    });

    test('coverage counts distinct ayahs; voiding keeps history', () async {
      final (s, a) = await setup();
      await add(s, a, surah: 2, from: 141, to: 143);
      await add(s, a, surah: 2, from: 142, to: 150);
      final cover = {for (final j in await progress.juzCoverage(a, memorization: true)) j.juz: j.covered};
      expect(cover[1], 1);
      expect(cover[2], 9); // 142..150, overlap counted once
      final all = await progress.studentHistory(a);
      await progress.voidRecord(memorization: true, id: all.first.id, reason: 'خطأ');
      expect((await progress.studentHistory(a)).length, 2, reason: 'voided record stays in history');
      expect((await progress.studentHistory(a)).where((x) => x.voided).length, 1);
    });

    test('custom levels', () async {
      await progress.addLevel(LevelKind.memorization, 'حافظة');
      expect((await progress.levels(LevelKind.memorization)).last.name, 'حافظة');
      await expectLater(progress.addLevel(LevelKind.memorization, 'مبتدئة'), throwsA(isA<AppException>()));
    });
  });

  group('payments', () {
    test('500 DZD month: partial then full; over-payment, double tap and non-teachers are rejected', () async {
      final g = await groups.create('ف', null);
      await students.create(woman('سارة', groupId: g));
      await payments.ensureMonth(thisMonth);
      final p = (await payments.monthRows(thisMonth)).single;
      expect((p.amountDue, p.sessionsCovered), (500, 4));

      Future<int> pay(int amount, String key, {UserRole role = UserRole.teacher}) => payments.recordPayment(
          periodId: p.periodId, amount: amount, paidOn: today, method: PaymentMethod.cash, role: role, teacherId: 1, idempotencyKey: key);

      await pay(300, 'k1');
      expect((await payments.period(p.periodId))!.status, PaymentStatus.partial);
      await expectLater(pay(200, 'k1'), throwsA(isA<AppException>()), reason: 'same idempotency key = double tap');
      await expectLater(pay(200, 'k9', role: UserRole.admin), throwsA(isA<AppException>()), reason: 'only the teacher confirms payments');
      await expectLater(pay(600, 'k8'), throwsA(isA<AppException>()), reason: 'more than what is owed');
      final id = await pay(200, 'k2');
      expect((await payments.period(p.periodId))!.status, PaymentStatus.paid);
      await expectLater(pay(1, 'k7'), throwsA(isA<AppException>()), reason: 'already fully paid');

      final receipt = (await payments.receipt(id))!;
      expect((receipt.amount, receipt.remaining, receipt.teacherName), (200, 0, 'إكرام'));
      await payments.voidPayment(paymentId: id, role: UserRole.teacher, reason: 'خطأ');
      expect((await payments.period(p.periodId))!.status, PaymentStatus.partial, reason: 'voiding re-opens the balance');
      final s = await payments.summary(thisMonth);
      expect((s.expected, s.collected), (500, 300));
    });
  });

  group('reports & exports', () {
    test('every report builds; PDF and Excel bytes are valid files', () async {
      final g = await groups.create('الفوج الأول', null);
      final a = await students.create(woman('سارة', groupId: g));
      final s = await sessions.create(groupId: g, date: today, startMinutes: 480, endMinutes: 720);
      await sessions.setAttendance(sessionId: s, studentId: a, status: AttendanceStatus.absent, reasonCode: AbsenceReason.travel);
      await payments.ensureMonth(thisMonth);

      final all = [
        await reports.studentList(),
        await reports.studentReport(a),
        await reports.quranProgressReport(a),
        await reports.attendanceReport(StudentCategory.woman, thisMonth),
        await reports.attendanceReport(StudentCategory.child, thisMonth),
        await reports.monthlyStatsReport(thisMonth),
        await reports.financialReport(thisMonth),
        await reports.groupReport(g, 'الفوج الأول', thisMonth),
      ];
      for (final r in all) {
        expect(r.sections, isNotEmpty, reason: r.title);
        final xlsx = ExcelExporter.report(r);
        expect(xlsx.length, greaterThan(1000), reason: r.title);
        expect(xlsx.sublist(0, 2), [0x50, 0x4B], reason: '${r.title}: .xlsx is a zip ("PK")');
      }
      // The fonts are loaded from the app's own assets (declared in pubspec.yaml)
      final fonts = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
      expect(fonts.lengthInBytes, greaterThan(100000));
      final pdf = await PdfExporter.report(all[3]);
      expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
    });

    test('percent formatting', () {
      expect(ReportsRepository.pct(null), '—');
      expect(ReportsRepository.pct(0.857), '86%');
    });
  });

  test('Validators agree with the database: ayah range helper', () {
    expect(Validators.ayahRange(surahAyahCount: 7, start: 1, end: 7), isNull);
  });
}
