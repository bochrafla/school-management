import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/month_navigator.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../data/repositories/reports_repository.dart';
import '../../domain/enums.dart';
import '../reports/export_sheet.dart';
import '../students/student_detail_page.dart';

/// "الحضور والغياب": attendance rate and absences, women and children reported separately.
class AbsenceReportPage extends ConsumerStatefulWidget {
  const AbsenceReportPage({super.key, this.initialCategory = StudentCategory.woman});
  final StudentCategory initialCategory;

  @override
  ConsumerState<AbsenceReportPage> createState() => _AbsenceReportPageState();
}

class _AbsenceReportPageState extends ConsumerState<AbsenceReportPage> {
  late StudentCategory _category = widget.initialCategory;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  int? _groupId;
  bool _bySession = false;
  int? _sessionId;
  String _kind = 'all';

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    final summary = ref.watch(attendanceSummaryProvider((month: _month, groupId: _groupId)));
    final groupName = groups.where((g) => g.id == _groupId).isEmpty ? null : groups.firstWhere((g) => g.id == _groupId).name;

    return Scaffold(
      appBar: appBar('الحضور والغياب', actions: [
        IconButton(
          tooltip: 'تصدير التقرير',
          icon: const Icon(Icons.ios_share_rounded, color: AppColors.emerald),
          onPressed: () => showExportSheet(context, ref, () => ref.read(reportsRepositoryProvider).attendanceReport(_category, _month, groupId: _groupId, groupName: groupName)),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        MonthNavigator(month: _month, onChanged: (m) => setState(() { _month = m; _sessionId = null; })),
        if (groups.isNotEmpty)
          SelectField<int>(
            label: 'الفوج',
            value: _groupId,
            allowClear: true,
            clearLabel: 'كل الأفواج',
            options: [for (final g in groups) SelectOption(g.id, g.name)],
            onChanged: (v) => setState(() => _groupId = v),
          ),
        const SizedBox(height: 12),
        AsyncBody<Map<StudentCategory, AttendanceCounts>>(
          value: summary,
          builder: (m) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _CategoryStats(title: 'النساء', icon: Icons.woman_rounded, counts: m[StudentCategory.woman]!, selected: _category == StudentCategory.woman, onTap: () => setState(() => _category = StudentCategory.woman))),
            const SizedBox(width: 10),
            Expanded(child: _CategoryStats(title: 'الأطفال', icon: Icons.child_care_rounded, counts: m[StudentCategory.child]!, selected: _category == StudentCategory.child, onTap: () => setState(() => _category = StudentCategory.child))),
          ]),
        ),
        SectionTitle(_category == StudentCategory.woman ? 'غيابات النساء' : 'غيابات الأطفال'),
        ChoiceRow<bool>(options: const [(false, 'ملخص الشهر'), (true, 'حسب الحصة')], value: _bySession, onChanged: (v) => setState(() { _bySession = v; _sessionId = null; })),
        const SizedBox(height: 8),
        ChoiceRow<String>(options: const [('all', 'كل الغيابات'), ('unjustified', 'غير مبررة'), ('justified', 'مبررة')], value: _kind, onChanged: (v) => setState(() => _kind = v)),
        const SizedBox(height: 12),
        if (_bySession) _BySession(category: _category, month: _month, groupId: _groupId, kind: _kind, sessionId: _sessionId, onPick: (id) => setState(() => _sessionId = id)) else _ByMonth(category: _category, month: _month, groupId: _groupId, kind: _kind),
      ]),
    );
  }
}

class _CategoryStats extends StatelessWidget {
  const _CategoryStats({required this.title, required this.icon, required this.counts, required this.selected, required this.onTap});
  final String title;
  final IconData icon;
  final AttendanceCounts counts;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: Material(
          color: selected ? AppColors.emerald : AppColors.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: selected ? AppColors.emerald : AppColors.beige)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Icon(icon, color: selected ? AppColors.gold : AppColors.emerald), const SizedBox(width: 6), Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: selected ? AppColors.ivory : AppColors.emerald))]),
                const SizedBox(height: 8),
                Text(ReportsRepository.pct(counts.rate), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: selected ? AppColors.ivory : AppColors.emerald)),
                Text('نسبة الحضور', style: TextStyle(fontSize: 12, color: selected ? AppColors.beige : AppColors.muted)),
                const SizedBox(height: 8),
                _line('إجمالي الغيابات', counts.absences, selected),
                _line('غير مبررة', counts.absent, selected),
                _line('مبررة', counts.excused, selected),
              ]),
            ),
          ),
        ),
      );

  Widget _line(String label, int value, bool selected) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: selected ? AppColors.beige : AppColors.muted))),
          Text('$value', style: TextStyle(fontWeight: FontWeight.w800, color: selected ? AppColors.ivory : AppColors.ink)),
        ]),
      );
}

class _ByMonth extends ConsumerWidget {
  const _ByMonth({required this.category, required this.month, required this.groupId, required this.kind});
  final StudentCategory category;
  final DateTime month;
  final int? groupId;
  final String kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perStudent = ref.watch(absencePerStudentProvider(AbsenceQuery(category, month, groupId: groupId)));
    final details = ref.watch(absenceDetailsProvider(AbsenceQuery(category, month, groupId: groupId, kind: kind)));
    final threshold = ref.watch(absenceThresholdProvider).value ?? 3;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AsyncBody<List<AbsenceStudentRow>>(
        value: perStudent,
        builder: (rows) {
          final withAbsences = rows.where((r) => r.counts.absences > 0).toList()..sort((a, b) => b.counts.absences.compareTo(a.counts.absences));
          if (withAbsences.isEmpty) return const AppCard(child: Text('لا توجد غيابات مسجَّلة في هذا الشهر', style: AppText.statLabel));
          final repeated = withAbsences.where((r) => r.counts.absences >= threshold).length;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (repeated > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Pill('$repeated طالبة بغيابات متكررة ($threshold فأكثر)', color: AppColors.danger, icon: Icons.warning_amber_rounded),
              ),
            for (final r in withAbsences)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentDetailPage(studentId: r.id))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${r.groupName ?? ''}  ·  حضور ${ReportsRepository.pct(r.counts.rate)}', style: AppText.statLabel),
                      ]),
                    ),
                    Wrap(spacing: 4, children: [
                      Pill('غير مبررة ${r.counts.absent}', color: AppColors.danger),
                      Pill('مبررة ${r.counts.excused}', color: AppColors.warning),
                      if (r.counts.absences >= threshold) const Pill('متكررة', color: AppColors.danger, filled: true),
                    ]),
                  ]),
                ),
              ),
          ]);
        },
      ),
      const SectionTitle('تفاصيل الغيابات'),
      AsyncBody<List<AbsenceDetail>>(value: details, builder: (rows) => _DetailList(rows: rows)),
    ]);
  }
}

class _BySession extends ConsumerWidget {
  const _BySession({required this.category, required this.month, required this.groupId, required this.kind, required this.sessionId, required this.onPick});
  final StudentCategory category;
  final DateTime month;
  final int? groupId;
  final String kind;
  final int? sessionId;
  final ValueChanged<int?> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(absenceSessionsProvider((category: category, month: month)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AsyncBody<List<SessionPick>>(
        value: sessions,
        builder: (list) => list.isEmpty
            ? const AppCard(child: Text('لا توجد حصص لهذه الفئة في هذا الشهر', style: AppText.statLabel))
            : SelectField<int>(
                label: 'اختاري الحصة',
                value: sessionId,
                options: [for (final s in list) SelectOption(s.id, '${ArabicFormat.dayAndMonth(IsoDate.parse(s.date))} · ${ArabicFormat.minutes(s.startMinutes)}', subtitle: s.groupName)],
                onChanged: onPick,
              ),
      ),
      const SizedBox(height: 12),
      if (sessionId == null)
        const Text('اختاري حصة لعرض الغائبات فيها', style: AppText.statLabel)
      else
        AsyncBody<List<AbsenceDetail>>(
          value: ref.watch(absenceDetailsProvider(AbsenceQuery(category, month, groupId: groupId, sessionId: sessionId, kind: kind))),
          builder: (rows) => rows.isEmpty ? const AppCard(child: Text('لا غياب في هذه الحصة 🌸', style: AppText.statLabel)) : _DetailList(rows: rows),
        ),
    ]);
  }
}

class _DetailList extends StatelessWidget {
  const _DetailList({required this.rows});
  final List<AbsenceDetail> rows;

  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? const AppCard(child: Text('لا توجد غيابات بهذه المواصفات', style: AppText.statLabel))
      : Column(children: [
          for (final d in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                    Pill(d.status.label, color: d.status == AttendanceStatus.excused ? AppColors.warning : AppColors.danger),
                  ]),
                  Text('${ArabicFormat.dayAndMonth(IsoDate.parse(d.date))} · ${d.groupName}', style: AppText.statLabel),
                  if (d.reasonCode != null || d.reason != null)
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text([if (d.reasonCode != null) d.reasonCode!.label, if (d.reason != null) d.reason!].join(': '))),
                  if (d.notes != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text('ملاحظة: ${d.notes}', style: AppText.statLabel)),
                ]),
              ),
            ),
        ]);
}
