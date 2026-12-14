import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/month_navigator.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../groups/student_picker_sheet.dart';
import 'export_sheet.dart';

/// All school reports, exportable as PDF and Excel.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  int? _groupId;

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    final repo = ref.read(reportsRepositoryProvider);
    final groupName = groups.where((g) => g.id == _groupId).isEmpty ? null : groups.firstWhere((g) => g.id == _groupId).name;

    Widget tile(IconData icon, String title, String subtitle, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: onTap,
            child: Row(children: [
              Container(width: 44, height: 44, decoration: const BoxDecoration(color: AppColors.beige, shape: BoxShape.circle), child: Icon(icon, color: AppColors.emerald)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text(subtitle, style: AppText.statLabel)])),
              const Icon(Icons.ios_share_rounded, color: AppColors.muted),
            ]),
          ),
        );

    Future<void> studentReport(bool quran) async {
      final s = await showStudentPicker(context, title: 'اختيار الطالبة');
      if (s == null || !context.mounted) return;
      await showExportSheet(context, ref, () => quran ? repo.quranProgressReport(s.id) : repo.studentReport(s.id));
    }

    return Scaffold(
      appBar: appBar('التقارير'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        const Text('الشهر والفوج يؤثران على التقارير الشهرية فقط.', style: AppText.statLabel),
        MonthNavigator(month: _month, onChanged: (m) => setState(() => _month = m)),
        if (groups.isNotEmpty)
          SelectField<int>(label: 'الفوج (اختياري)', value: _groupId, allowClear: true, clearLabel: 'كل الأفواج', options: [for (final g in groups) SelectOption(g.id, g.name)], onChanged: (v) => setState(() => _groupId = v)),
        const SizedBox(height: 16),
        tile(Icons.person_rounded, 'تقرير طالبة', 'البيانات والحضور والحفظ والمدفوعات', () => studentReport(false)),
        tile(Icons.auto_stories_rounded, 'تقرير الحفظ لطالبة', 'التقدم في كل جزء والسجل الكامل', () => studentReport(true)),
        tile(Icons.list_alt_rounded, 'قائمة الطالبات', 'كل الطالبات مع الفوج والهاتف', () => showExportSheet(context, ref, () => repo.studentList())),
        tile(Icons.child_care_rounded, 'حضور وغياب الأطفال', 'شهري، حسب الطالبة مع التفاصيل', () => showExportSheet(context, ref, () => repo.attendanceReport(StudentCategory.child, _month, groupId: _groupId, groupName: groupName))),
        tile(Icons.woman_rounded, 'حضور وغياب النساء', 'شهري، مع الغيابات المتكررة والمبررة', () => showExportSheet(context, ref, () => repo.attendanceReport(StudentCategory.woman, _month, groupId: _groupId, groupName: groupName))),
        tile(Icons.insights_rounded, 'إحصائيات المدرسة الشهرية', 'الطالبات والحصص والحفظ والحضور والمالية', () => showExportSheet(context, ref, () => repo.monthlyStatsReport(_month))),
        tile(Icons.payments_rounded, 'التقرير المالي الشهري', 'المتوقع والمحصّل وغير المدفوع', () => showExportSheet(context, ref, () => repo.financialReport(_month))),
        tile(Icons.diversity_3_rounded, 'تقرير فوج', _groupId == null ? 'اختاري فوجاً أعلاه أولاً' : 'الحضور والحفظ لكل طالبة في الفوج', () {
          if (_groupId == null || groupName == null) {
            showMessage(context, 'اختاري الفوج أولاً', error: true);
            return;
          }
          showExportSheet(context, ref, () => repo.groupReport(_groupId!, groupName, _month));
        }),
      ]),
    );
  }
}
