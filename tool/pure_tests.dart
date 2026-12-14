// Plain-Dart assertions for the modules that do not need Flutter. Run: sh tool/check_pure.sh
import 'package:omar_quran_school/core/errors/app_exception.dart';
import 'package:omar_quran_school/core/l10n/arabic_format.dart';
import 'package:omar_quran_school/core/utils/arabic_search.dart';
import 'package:omar_quran_school/core/utils/digits.dart';
import 'package:omar_quran_school/domain/quran_structure.dart';
import 'package:omar_quran_school/core/utils/iso_date.dart';
import 'package:omar_quran_school/core/utils/month_series.dart';
import 'package:omar_quran_school/domain/calendar_math.dart';
import 'package:omar_quran_school/domain/enums.dart';
import 'package:omar_quran_school/domain/permissions.dart';
import 'package:omar_quran_school/domain/schedule_generator.dart';
import 'package:omar_quran_school/domain/validators.dart';

int _passed = 0;
void check(String name, bool cond) {
  if (!cond) {
    print('FAIL  $name');
    throw StateError('failed: $name');
  }
  _passed++;
}

void main() {
  final today = DateTime(2026, 12, 5);

  // ---- digits & phones
  check('arabic-indic digits -> latin', Digits.toLatin('٠٦٦١٢٣٤٥٦٧') == '0661234567');
  check('phone normalised', Validators.normalizePhone('٠٥٥٠ 12-34.56') == '05501234 56'.replaceAll(' ', ''));
  check('valid phone', Validators.phone('0550123456') == null && Validators.phone('+213550123456') == null);
  check('empty phone ok unless required', Validators.phone('') == null && Validators.phone('', required: true) != null);
  check('bad phone', Validators.phone('12ab') != null && Validators.phone('123') != null);

  // ---- birth dates
  check('child needs dob', Validators.birthDate(null, StudentCategory.child, today) != null);
  check('woman dob optional', Validators.birthDate(null, StudentCategory.woman, today) == null);
  check('child 10y ok', Validators.birthDate('2016-05-01', StudentCategory.child, today) == null);
  check('child 18y rejected', Validators.birthDate('2008-12-05', StudentCategory.child, today) != null);
  check('child turning 18 tomorrow ok', Validators.birthDate('2008-12-06', StudentCategory.child, today) == null);
  check('future dob rejected', Validators.birthDate('2027-01-01', StudentCategory.woman, today) != null);
  check('2026-02-31 rejected', Validators.tryParseIso('2026-02-31') == null && Validators.tryParseIso('2026-02-28') != null);
  check('age calc', Validators.ageOn(DateTime(2000, 12, 6), today) == 25 && Validators.ageOn(DateTime(2000, 12, 5), today) == 26);

  // ---- student input
  const child = StudentInput(firstName: 'آية', lastName: 'قاسم', category: StudentCategory.child, registrationDate: '2026-09-01', dateOfBirth: '2016-05-01');
  check('child without mother phone invalid', child.validate(today).containsKey('motherPhone'));
  const ok = StudentInput(firstName: 'آية', lastName: 'قاسم', category: StudentCategory.child, registrationDate: '2026-09-01', dateOfBirth: '2016-05-01', motherPhone: '0661000000');
  check('valid child', ok.validate(today).isEmpty);
  const half = StudentInput(firstName: 'a', lastName: 'b', category: StudentCategory.woman, registrationDate: '2026-09-01', initialSurahId: 2);
  check('initial position needs both', half.validate(today).containsKey('initialPosition'));
  const future = StudentInput(firstName: 'a', lastName: 'b', category: StudentCategory.woman, registrationDate: '2027-01-01');
  check('registration in future rejected', future.validate(today).containsKey('registrationDate'));
  check('blank names rejected', const StudentInput(firstName: ' ', lastName: '', category: StudentCategory.woman, registrationDate: '2026-09-01').validate(today).length == 2);

  // ---- ayah range / payment / time
  check('ayah range ok', Validators.ayahRange(surahAyahCount: 7, start: 1, end: 7) == null);
  check('ayah beyond surah', Validators.ayahRange(surahAyahCount: 7, start: 1, end: 8) != null);
  check('end before start', Validators.ayahRange(surahAyahCount: 286, start: 10, end: 5) != null);
  check('missing ayah', Validators.ayahRange(surahAyahCount: 7, start: null, end: 3) != null);
  check('time range', Validators.timeRange(480, 720) == null && Validators.timeRange(720, 720) != null);
  check('payment amounts', Validators.paymentAmount(200, remaining: 500) == null &&
      Validators.paymentAmount(0, remaining: 500) != null && Validators.paymentAmount(600, remaining: 500) != null &&
      Validators.paymentAmount(null, remaining: 500) != null);

  // ---- recurring schedule: Friday (5) 08:00-12:00 for group 1, starting 2026-09-01
  const friday = ScheduleRule(id: 7, groupId: 1, weekday: DateTime.friday, startMinutes: 480, endMinutes: 720, validFrom: '2026-09-01');
  final dec = ScheduleGenerator.plan([friday], DateTime(2026, 12, 1), DateTime(2027, 1, 1));
  check('Fridays of Dec 2026 = 4,11,18,25', dec.map((p) => p.date).join(',') == '2026-12-04,2026-12-11,2026-12-18,2026-12-25');
  check('planned session carries rule data', dec.first == const PlannedSession(1, 7, '2026-12-04', 480, 720));
  const ended = ScheduleRule(id: 8, groupId: 1, weekday: DateTime.friday, startMinutes: 480, endMinutes: 720, validFrom: '2026-09-01', validTo: '2026-12-10');
  check('validTo respected', ScheduleGenerator.plan([ended], DateTime(2026, 12, 1), DateTime(2027, 1, 1)).length == 1);
  const later = ScheduleRule(id: 9, groupId: 1, weekday: DateTime.friday, startMinutes: 480, endMinutes: 720, validFrom: '2026-12-15');
  check('validFrom respected', ScheduleGenerator.plan([later], DateTime(2026, 12, 1), DateTime(2027, 1, 1)).length == 2);
  const two = ScheduleRule(id: 10, groupId: 2, weekday: DateTime.sunday, startMinutes: 900, endMinutes: 1020, validFrom: '2026-01-01');
  check('two rules interleave', ScheduleGenerator.plan([friday, two], DateTime(2026, 12, 4), DateTime(2026, 12, 7)).length == 2);
  check('every Friday Sep-Dec 2026 (rule starts 09-01) = 17, no DST drift', ScheduleGenerator.plan([friday], DateTime(2026, 1, 1), DateTime(2027, 1, 1)).length == 17);

  // ---- calendar
  final week = CalendarMath.weekDays(DateTime(2026, 12, 4)); // Friday Dec 4 -> week Sat Nov 28 .. Fri Dec 4
  check('week starts Saturday', week.first == DateTime(2026, 11, 28) && week.last == DateTime(2026, 12, 4) && week.first.weekday == DateTime.saturday);
  check('Saturday is its own week start', CalendarMath.weekStart(DateTime(2026, 12, 5)) == DateTime(2026, 12, 5));
  final grid = CalendarMath.monthGrid(DateTime(2026, 12, 1)); // Dec 1 2026 is a Tuesday
  check('grid rows of 7', grid.every((r) => r.length == 7));
  check('grid starts Sat: Dec 1 (Tue) sits in 4th column', grid.first.indexOf(DateTime(2026, 12, 1)) == 3);
  check('grid has all 31 days once', grid.expand((r) => r).whereType<DateTime>().length == 31);
  check('addMonths wraps year', CalendarMath.addMonths(DateTime(2026, 12, 15), 1) == DateTime(2027, 1, 1) && CalendarMath.addMonths(DateTime(2026, 1, 20), -1) == DateTime(2025, 12, 1));

  // ---- formats & dates
  check('Arabic day', ArabicFormat.dayAndMonth(DateTime(2026, 12, 4)) == 'الجمعة 04 ديسمبر');
  check('period label', ArabicFormat.periodLabel('2026-12') == 'ديسمبر 2026' && ArabicFormat.periodLabel('2027-01') == 'جانفي 2027');
  check('time range text', ArabicFormat.timeRange(480, 720) == '08:00 – 12:00');
  check('dzd', ArabicFormat.dzd(500) == '500 دج' && ArabicFormat.dzd(12500) == '12\u00A0500 دج' && ArabicFormat.dzd(0) == '0 دج');
  check('iso helpers', IsoDate.monthOf(DateTime(2026, 3, 9)) == '2026-03' && IsoDate.firstOfNextMonth(DateTime(2026, 12, 20)) == '2027-01-01');

  // ---- permissions & error mapping
  check('only teacher confirms payments', Permissions.can(UserRole.teacher, Permission.confirmPayment) && !Permissions.can(UserRole.admin, Permission.confirmPayment));
  check('admin can manage accounts', Permissions.can(UserRole.admin, Permission.manageAccounts));
  check('duplicate group message', arabicMessageFor(Exception('UNIQUE constraint failed: learning_groups.name')).contains('الفوج'));
  check('overpay message', arabicMessageFor(Exception('payment exceeds the amount due for this month')).contains('المتبقي'));
  check('unknown error is generic, never leaks SQL', !arabicMessageFor(Exception('SELECT * FROM students boom')).contains('SELECT'));
  check('AppException passes through', arabicMessageFor(const AppException('رسالة')) == 'رسالة');

  // ---- chart month series
  final keys = MonthSeries.lastKeys(6, DateTime(2026, 12, 13));
  check('last 6 months', keys.join(',') == '2026-07,2026-08,2026-09,2026-10,2026-11,2026-12');
  check('year wrap', MonthSeries.lastKeys(3, DateTime(2027, 1, 5)).join(',') == '2026-11,2026-12,2027-01');
  check('gaps filled with zero', MonthSeries.align(keys, {'2026-09': 40, '2026-12': 7}).join(',') == '0.0,0.0,40.0,0.0,0.0,7.0');
  check('short label', MonthSeries.shortLabel('2026-12') == 'ديسمبر');

  // ---- Quran structure
  check('juz boundaries', QuranStructure.juzOf(1, 1) == 1 && QuranStructure.juzOf(2, 141) == 1 && QuranStructure.juzOf(2, 142) == 2 &&
      QuranStructure.juzOf(2, 253) == 3 && QuranStructure.juzOf(18, 74) == 15 && QuranStructure.juzOf(18, 75) == 16 &&
      QuranStructure.juzOf(78, 1) == 30 && QuranStructure.juzOf(114, 6) == 30);
  check('next ayah within / across surahs', QuranStructure.next(2, 5) == (surahId: 2, ayah: 6) && QuranStructure.next(1, 7) == (surahId: 2, ayah: 1) &&
      QuranStructure.next(114, 6) == (surahId: 114, ayah: 6));

  // ---- Arabic-insensitive search
  check('hamza/diacritics ignored', ArabicSearch.matches('الإخلاص', 'الاخلاص') && ArabicSearch.matches('آل عمران', 'ال عمران') &&
      ArabicSearch.matches('الفَاتِحَة', 'فاتحه') && !ArabicSearch.matches('البقرة', 'النساء') && ArabicSearch.matches('أي شيء', ''));

  print('pure-Dart checks: $_passed passed');
}
