import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/month_series.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/bars_chart.dart';
import '../../core/widgets/pill.dart';
import '../../data/models.dart';
import '../../domain/quran_structure.dart';
import 'progress_history_page.dart';

/// Levels, current position, juz coverage, monthly charts and the latest records of one student.
class StudentProgressCard extends ConsumerStatefulWidget {
  const StudentProgressCard({super.key, required this.student});
  final StudentDetail student;

  @override
  ConsumerState<StudentProgressCard> createState() => _StudentProgressCardState();
}

class _StudentProgressCardState extends ConsumerState<StudentProgressCard> {
  bool _memorization = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.student;
    final surahs = ref.watch(surahsProvider).value ?? const <SurahInfo>[];
    final history = ref.watch(studentHistoryProvider(s.id));
    final coverage = ref.watch(juzCoverageProvider((studentId: s.id, memorization: _memorization)));
    final pos = s.currentPosition;
    final posSurah = pos == null || surahs.isEmpty ? null : surahs.firstWhere((x) => x.id == pos.surahId, orElse: () => surahs.first);
    final keys = MonthSeries.lastKeys(6, DateTime.now());
    final labels = [for (final k in keys) MonthSeries.shortLabel(k)];

    List<double> monthly(bool mem) {
      final data = ref.watch(monthlyProgressProvider((memorization: mem, studentId: s.id))).value ?? const <MonthValue>[];
      return MonthSeries.align(keys, {for (final m in data) m.month: m.value});
    }

    return Column(children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 4, children: [
            Pill('مستوى الحفظ: ${s.memorizationLevel ?? 'غير محدد'}', color: AppColors.success, icon: Icons.auto_stories_rounded),
            Pill('مستوى المراجعة: ${s.revisionLevel ?? 'غير محدد'}', color: AppColors.emerald, icon: Icons.replay_rounded),
          ]),
          const SizedBox(height: 12),
          if (posSurah != null)
            Text('آخر موضع: سورة ${posSurah.name} · الآية ${pos!.ayah} · الجزء ${QuranStructure.juzOf(pos.surahId, pos.ayah)}', style: const TextStyle(fontWeight: FontWeight.w700))
          else
            const Text('لم يُسجَّل حفظ بعد', style: AppText.statLabel),
          const SizedBox(height: 14),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: true, label: Text('الحفظ')), ButtonSegment(value: false, label: Text('المراجعة'))],
            selected: {_memorization},
            onSelectionChanged: (v) => setState(() => _memorization = v.first),
          ),
          const SizedBox(height: 12),
          AsyncBody<List<JuzCoverage>>(
            value: coverage,
            builder: (list) {
              final covered = list.fold<int>(0, (a, b) => a + b.covered);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$covered آية من 6236 (${(covered / 6236 * 100).toStringAsFixed(1)}%) · ${list.where((j) => j.total > 0 && j.covered == j.total).length} أجزاء مكتملة', style: AppText.statLabel),
                const SizedBox(height: 10),
                _JuzGrid(list: list, color: _memorization ? AppColors.success : AppColors.emerald),
              ]);
            },
          ),
        ]),
      ),
      const SizedBox(height: 12),
      ChartCard(title: 'آيات محفوظة شهرياً', child: BarsChart(labels: labels, series: [ChartSeries('حفظ', AppColors.success, monthly(true))])),
      const SizedBox(height: 12),
      ChartCard(title: 'آيات مراجَعة شهرياً', child: BarsChart(labels: labels, series: [ChartSeries('مراجعة', AppColors.emerald, monthly(false))])),
      const SizedBox(height: 12),
      AppCard(
        child: AsyncBody<List<ProgressItem>>(
          value: history,
          builder: (all) {
            final recent = all.where((h) => !h.voided).take(5).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('آخر التسجيلات', style: AppText.sectionTitle),
              if (recent.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('لا توجد تسجيلات بعد', style: AppText.statLabel)),
              for (final h in recent)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(h.isMemorization ? Icons.auto_stories_rounded : Icons.replay_rounded, color: h.isMemorization ? AppColors.success : AppColors.emerald),
                  title: Text(h.range, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${h.date} · ${h.juzText} · ${h.evaluation}'),
                ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProgressHistoryPage(studentId: s.id))),
                  child: const Text('السجل الكامل'),
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}

/// 30 cells (one per juz); the more of the juz is covered the darker the cell.
class _JuzGrid extends StatelessWidget {
  const _JuzGrid({required this.list, required this.color});
  final List<JuzCoverage> list;
  final Color color;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final j in list)
          Tooltip(
            message: 'الجزء ${j.juz}: ${j.covered} من ${j.total} آية',
            child: Semantics(
              label: 'الجزء ${j.juz}: ${(j.fraction * 100).round()}%',
              child: Container(
                width: 46,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Color.alphaBlend(color.withValues(alpha: 0.12 + 0.88 * j.fraction), AppColors.card),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: j.fraction >= 1 ? AppColors.gold : AppColors.beige, width: j.fraction >= 1 ? 2 : 1),
                ),
                child: Text('${j.juz}', style: TextStyle(fontWeight: FontWeight.w800, color: j.fraction > 0.55 ? Colors.white : AppColors.ink)),
              ),
            ),
          ),
      ]);
}
