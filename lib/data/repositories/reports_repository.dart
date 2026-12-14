import '../../core/l10n/arabic_format.dart';
import '../../core/utils/iso_date.dart';
import '../../domain/enums.dart';
import '../../domain/report_model.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';
import 'attendance_reports_repository.dart';
import 'payments_repository.dart';
import 'progress_repository.dart';
import 'settings_repository.dart';
import 'students_repository.dart';

/// Builds every report as plain tables; PdfExporter / ExcelExporter print them all.
class ReportsRepository {
  ReportsRepository(this._db, this._students, this._progress, this._attendance, this._payments, this._settings);
  final Db _db;
  final StudentsRepository _students;
  final ProgressRepository _progress;
  final AttendanceReportsRepository _attendance;
  final PaymentsRepository _payments;
  final SettingsRepository _settings;

  static String monthLabel(DateTime m) => '${ArabicFormat.months[m.month - 1]} ${m.year}';
  static String pct(double? r) => r == null ? '—' : '${(r * 100).round()}%';
  static String _n(Object? v) => (v == null || '$v'.isEmpty) ? '—' : '$v';

  // ------------------------------------------------------------------ student list
  Future<Report> studentList({StudentFilter filter = const StudentFilter(status: 'all')}) async {
    final students = await _students.list(filter);
    return Report(
      title: 'قائمة الطالبات',
      subtitle: [
        if (filter.category != null) filter.category!.pluralLabel,
        if (filter.status != 'all') (filter.status == 'active' ? 'النشطات' : 'المؤرشفات'),
      ].join(' · '),
      fileName: 'students',
      sections: [
        ReportSection(
          summary: {
            'عدد الطالبات': '${students.length}',
            'الأطفال': '${students.where((s) => s.category == StudentCategory.child).length}',
            'النساء': '${students.where((s) => s.category == StudentCategory.woman).length}',
          },
          columns: const ['الرمز', 'الاسم', 'الفئة', 'الفوج', 'الهاتف', 'مستوى الحفظ', 'الحالة'],
          rows: [
            for (final s in students)
              [s.code, s.fullName, s.category.label, _n(s.groupName), _n(s.phone ?? s.motherPhone), _n(s.memorizationLevel), s.status.label],
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ individual student
  Future<Report> studentReport(int studentId) async {
    final s = await _students.detail(studentId);
    if (s == null) return const Report(title: 'تقرير الطالبة', subtitle: 'غير موجودة', sections: []);
    final surahs = await _progress.surahs();
    final pos = s.currentPosition;
    final position = pos == null ? '—' : 'سورة ${surahs.firstWhere((x) => x.id == pos.surahId).name} (${pos.ayah})';
    final att = await _attendance.student(studentId);
    final history = (await _progress.studentHistory(studentId)).where((h) => !h.voided).toList();
    final payments = await _payments.studentPayments(studentId);
    final periods = await _payments.studentPeriods(studentId);

    return Report(
      title: 'تقرير الطالبة: ${s.fullName}',
      subtitle: '${s.code} · ${s.category.label}',
      fileName: 'student_${s.code}',
      sections: [
        ReportSection(title: 'البيانات الشخصية', summary: {
          'الرمز': s.code,
          'الفئة': s.category.label,
          'الفوج': _n(s.groupName),
          'تاريخ التسجيل': s.registrationDate,
          'تاريخ الميلاد': _n(s.dateOfBirth),
          'الهاتف': _n(s.phone),
          if (s.category == StudentCategory.child) 'هاتف الأم': _n(s.motherPhone),
          'مستوى الحفظ': _n(s.memorizationLevel),
          'مستوى المراجعة': _n(s.revisionLevel),
          'موضع الحفظ الحالي': position,
          'الحالة': s.status.label,
        }),
        ReportSection(title: 'الحضور والغياب', summary: {
          'حاضرة': '${att.present}',
          'غائبة': '${att.absent}',
          'غياب مبرر': '${att.excused}',
          'نسبة الحضور': pct(att.rate),
        }),
        ReportSection(
          title: 'سجل الحفظ والمراجعة',
          columns: const ['التاريخ', 'النوع', 'السورة والآيات', 'الجزء', 'التقييم', 'ملاحظات'],
          rows: [for (final h in history) [h.date, h.isMemorization ? 'حفظ' : 'مراجعة', h.range, h.juzText, h.evaluation, _n(h.comments)]],
        ),
        ReportSection(
          title: 'المدفوعات',
          columns: const ['الشهر', 'المبلغ', 'تاريخ الدفع', 'الحالة', 'رقم الوصل'],
          rows: [
            for (final p in payments)
              [p.period, ArabicFormat.dzd(p.amount), p.paidOn, p.voided ? 'ملغاة' : p.status.label, p.receiptNo],
          ],
          summary: {
            'أشهر مدفوعة': '${periods.where((p) => p.status == PaymentStatus.paid).length}',
            'أشهر غير مكتملة': '${periods.where((p) => p.status != PaymentStatus.paid).length}',
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ Quran progress
  Future<Report> quranProgressReport(int studentId) async {
    final s = await _students.detail(studentId);
    final mem = await _progress.juzCoverage(studentId, memorization: true);
    final rev = await _progress.juzCoverage(studentId, memorization: false);
    final history = (await _progress.studentHistory(studentId)).where((h) => !h.voided).toList();
    int total(List<JuzCoverage> l) => l.fold(0, (a, b) => a + b.covered);
    final memTotal = total(mem), revTotal = total(rev);
    return Report(
      title: 'تقرير الحفظ: ${s?.fullName ?? ''}',
      subtitle: s?.code ?? '',
      fileName: 'quran_${s?.code ?? studentId}',
      sections: [
        ReportSection(title: 'الملخص', summary: {
          'آيات محفوظة (دون تكرار)': '$memTotal من 6236 (${pct(memTotal / 6236)})',
          'آيات مراجَعة (دون تكرار)': '$revTotal من 6236 (${pct(revTotal / 6236)})',
          'أجزاء مكتملة الحفظ': '${mem.where((j) => j.covered == j.total && j.total > 0).length} من 30',
        }),
        ReportSection(
          title: 'التقدم حسب الجزء',
          columns: const ['الجزء', 'الحفظ', 'نسبة الحفظ', 'المراجعة', 'نسبة المراجعة'],
          rows: [
            for (var i = 0; i < 30; i++)
              ['${mem[i].juz}', '${mem[i].covered}/${mem[i].total}', pct(mem[i].fraction), '${rev[i].covered}/${rev[i].total}', pct(rev[i].fraction)],
          ],
        ),
        ReportSection(
          title: 'السجل الكامل',
          columns: const ['التاريخ', 'النوع', 'السورة والآيات', 'عدد الآيات', 'التقييم', 'ملاحظات'],
          rows: [for (final h in history) [h.date, h.isMemorization ? 'حفظ' : 'مراجعة', h.range, '${h.ayahCount}', h.evaluation, _n(h.comments)]],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ attendance (women / children)
  Future<Report> attendanceReport(StudentCategory category, DateTime month, {int? groupId, String? groupName}) async {
    final counts = (await _attendance.summary(month, groupId: groupId))[category]!;
    final perStudent = await _attendance.perStudent(category, month, groupId: groupId);
    final details = await _attendance.details(category, month, groupId: groupId);
    final threshold = await _settings.getInt('repeated_absence_threshold', fallback: 3);
    final repeated = perStudent.where((r) => r.counts.absences >= threshold).toList();
    final isWomen = category == StudentCategory.woman;

    return Report(
      title: isWomen ? 'تقرير حضور وغياب النساء' : 'تقرير حضور وغياب الأطفال',
      subtitle: [monthLabel(month), ?groupName].join(' · '),
      fileName: '${isWomen ? 'women' : 'children'}_attendance_${IsoDate.monthOf(month)}',
      sections: [
        ReportSection(title: 'الإحصائيات', summary: {
          'نسبة الحضور': pct(counts.rate),
          'إجمالي الغيابات': '${counts.absences}',
          'غياب مبرر': '${counts.excused}',
          'غياب غير مبرر': '${counts.absent}',
          'عدد تسجيلات الحضور': '${counts.total}',
        }),
        ReportSection(
          title: 'حسب الطالبة',
          columns: const ['الرمز', 'الاسم', 'الفوج', 'حاضرة', 'غائبة', 'غياب مبرر', 'مجموع الغيابات', 'نسبة الحضور'],
          rows: [
            for (final r in perStudent)
              [r.code, r.fullName, _n(r.groupName), '${r.counts.present}', '${r.counts.absent}', '${r.counts.excused}', '${r.counts.absences}', pct(r.counts.rate)],
          ],
        ),
        if (repeated.isNotEmpty)
          ReportSection(
            title: 'غيابات متكررة ($threshold فأكثر هذا الشهر)',
            columns: const ['الاسم', 'الفوج', 'مجموع الغيابات'],
            rows: [for (final r in repeated) [r.fullName, _n(r.groupName), '${r.counts.absences}']],
          ),
        ReportSection(
          title: 'تفاصيل الغيابات',
          columns: const ['التاريخ', 'الاسم', 'الفوج', 'النوع', 'السبب', 'ملاحظات المعلمة'],
          rows: [
            for (final d in details)
              [
                d.date,
                d.name,
                d.groupName,
                d.status.label,
                [if (d.reasonCode != null) d.reasonCode!.label, if (d.reason != null) d.reason!].join(': ').trim().isEmpty ? '—' : [if (d.reasonCode != null) d.reasonCode!.label, if (d.reason != null) d.reason!].join(': '),
                _n(d.notes),
              ],
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ monthly school statistics
  Future<Report> monthlyStatsReport(DateTime month) async {
    final from = IsoDate.firstOfMonth(month), to = IsoDate.firstOfNextMonth(month);
    final figures = MonthFigures.fromRow((await _db.rows(Q.schoolMonthFigures, [from, to])).first);
    final att = await _attendance.summary(month);
    final fin = await _payments.summary(month);
    final students = await _students.list(const StudentFilter(status: 'active'));
    final groups = (await _db.rows(Q.groupsList)).map(GroupRow.fromRow).toList();
    final w = att[StudentCategory.woman]!, c = att[StudentCategory.child]!;
    return Report(
      title: 'إحصائيات المدرسة الشهرية',
      subtitle: monthLabel(month),
      fileName: 'school_stats_${IsoDate.monthOf(month)}',
      sections: [
        ReportSection(title: 'الطالبات', summary: {
          'الطالبات النشطات': '${students.length}',
          'الأطفال': '${students.where((s) => s.category == StudentCategory.child).length}',
          'النساء': '${students.where((s) => s.category == StudentCategory.woman).length}',
          'عدد الأفواج': '${groups.length}',
        }),
        ReportSection(title: 'الحصص والحفظ', summary: {
          'حصص منجزة': '${figures.completedSessions}',
          'حصص ملغاة': '${figures.cancelledSessions}',
          'آيات جديدة محفوظة': '${figures.memorizedAyahs}',
          'آيات مراجَعة': '${figures.revisedAyahs}',
        }),
        ReportSection(
          title: 'الحضور',
          columns: const ['الفئة', 'نسبة الحضور', 'حاضرة', 'غياب غير مبرر', 'غياب مبرر'],
          rows: [
            ['النساء', pct(w.rate), '${w.present}', '${w.absent}', '${w.excused}'],
            ['الأطفال', pct(c.rate), '${c.present}', '${c.absent}', '${c.excused}'],
          ],
        ),
        ReportSection(title: 'المالية', summary: {
          'المتوقع': ArabicFormat.dzd(fin.expected),
          'المحصّل': ArabicFormat.dzd(fin.collected),
          'المتبقي': ArabicFormat.dzd(fin.outstanding),
          'اشتراكات مدفوعة': '${fin.paidCount}',
          'دفع جزئي': '${fin.partialCount}',
          'غير مدفوعة': '${fin.unpaidCount}',
        }),
        ReportSection(
          title: 'الأفواج',
          columns: const ['الفوج', 'عدد الطالبات'],
          rows: [for (final g in groups) [g.name, '${g.memberCount}']],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ monthly finance
  Future<Report> financialReport(DateTime month) async {
    final fin = await _payments.summary(month);
    final received = await _payments.paymentsInMonth(month);
    final unpaid = (await _payments.monthRows(month)).where((p) => p.status != PaymentStatus.paid).toList();
    final names = {for (final m in PaymentMethod.values) m.name: m.label};
    return Report(
      title: 'التقرير المالي الشهري',
      subtitle: monthLabel(month),
      fileName: 'finance_${IsoDate.monthOf(month)}',
      sections: [
        ReportSection(title: 'الملخص', summary: {
          'الدخل المتوقع': ArabicFormat.dzd(fin.expected),
          'الدخل المحصّل': ArabicFormat.dzd(fin.collected),
          'المتبقي': ArabicFormat.dzd(fin.outstanding),
          'اشتراكات مدفوعة': '${fin.paidCount}',
          'دفع جزئي': '${fin.partialCount}',
          'غير مدفوعة': '${fin.unpaidCount}',
        }),
        ReportSection(
          title: 'المبالغ المستلمة هذا الشهر',
          columns: const ['التاريخ', 'رقم الوصل', 'الطالبة', 'المبلغ', 'الطريقة'],
          rows: [
            for (final r in received)
              ['${r['paid_on']}', '${r['receipt_no']}', '${r['first_name']} ${r['last_name']}', ArabicFormat.dzd((r['amount'] as num).toInt()), names['${r['method']}'] ?? '${r['method']}'],
          ],
        ),
        ReportSection(
          title: 'اشتراكات غير مكتملة',
          columns: const ['الرمز', 'الطالبة', 'المستحق', 'المدفوع', 'المتبقي', 'الحالة'],
          rows: [for (final p in unpaid) [p.code, p.fullName, ArabicFormat.dzd(p.amountDue), ArabicFormat.dzd(p.paid), ArabicFormat.dzd(p.remaining), p.status.label]],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ group
  Future<Report> groupReport(int groupId, String groupName, DateTime month) async {
    final rows = (await _db.rows(Q.groupReport, [groupId, IsoDate.firstOfMonth(month), IsoDate.firstOfNextMonth(month)])).map(GroupReportRow.fromRow).toList();
    return Report(
      title: 'تقرير الفوج: $groupName',
      subtitle: monthLabel(month),
      fileName: 'group_${IsoDate.monthOf(month)}',
      sections: [
        ReportSection(
          summary: {'عدد الطالبات': '${rows.length}', 'آيات محفوظة هذا الشهر': '${rows.fold<int>(0, (a, b) => a + b.memorized)}'},
          columns: const ['الرمز', 'الاسم', 'الفئة', 'حضور', 'من أصل', 'نسبة الحضور', 'آيات محفوظة'],
          rows: [for (final r in rows) [r.code, r.name, r.category.label, '${r.present}', '${r.total}', pct(r.total == 0 ? null : r.present / r.total), '${r.memorized}']],
        ),
      ],
    );
  }
}
