import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/utils/month_series.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/bars_chart.dart';
import '../../core/widgets/islamic_pattern.dart';
import '../../core/widgets/school_logo.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/stat_tile.dart';
import '../../data/models.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../../domain/enums.dart';
import '../auth/auth_controller.dart';
import '../sessions/session_workspace_page.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final name = auth is AuthUnlocked ? auth.teacher.fullName : '';
    final stats = ref.watch(dashboardStatsProvider);

    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: _Hero(name: name)),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        sliver: SliverToBoxAdapter(
          child: AsyncBody<DashboardStats>(
            value: stats,
            builder: (s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const _Upcoming(),
              ..._figures(s),
              const SectionTitle('الحفظ والمراجعة (آخر 6 أشهر)'),
              const _ProgressCharts(),
              const SectionTitle('الحضور (آخر 6 أشهر)'),
              const _AttendanceChart(),
              const SectionTitle('النظرة المالية'),
              const _FinanceOverview(),
              const SectionTitle('آخر الأنشطة'),
              const _Recent(),
            ]),
          ),
        ),
      ),
    ]);
  }

  List<Widget> _figures(DashboardStats s) => [
        const SectionTitle(S.dashStudents),
        StatGrid(children: [
          StatTile(icon: Icons.groups_rounded, value: '${s.totalStudents}', label: S.totalStudents),
          StatTile(icon: Icons.verified_rounded, value: '${s.activeStudents}', label: S.activeStudents),
          StatTile(icon: Icons.child_care_rounded, value: '${s.totalChildren}', label: S.totalGirls),
          StatTile(icon: Icons.woman_rounded, value: '${s.totalWomen}', label: S.totalWomen),
          StatTile(icon: Icons.diversity_3_rounded, value: '${s.totalGroups}', label: S.totalGroups),
        ]),
        const SectionTitle(S.dashSessions),
        StatGrid(children: [
          StatTile(icon: Icons.today_rounded, value: '${s.sessionsToday}', label: S.sessionsToday),
          StatTile(icon: Icons.event_available_rounded, value: '${s.sessionsUpcoming}', label: S.sessionsUpcoming),
        ]),
        const SectionTitle(S.dashFinance),
        StatGrid(children: [
          StatTile(icon: Icons.payments_rounded, value: ArabicFormat.dzd(s.monthlyIncomeDzd), label: S.monthlyIncome, accent: AppColors.goldDeep),
          StatTile(icon: Icons.check_circle_rounded, value: '${s.paidSubscriptions}', label: S.paidSubs, accent: AppColors.success),
          StatTile(icon: Icons.pending_actions_rounded, value: '${s.unpaidSubscriptions}', label: S.unpaidSubs, accent: AppColors.warning),
        ]),
        const SectionTitle(S.dashAbsences),
        StatGrid(children: [
          StatTile(icon: Icons.event_busy_rounded, value: '${s.absencesTotal}', label: S.absencesAll, accent: AppColors.danger),
          StatTile(icon: Icons.woman_rounded, value: '${s.absencesWomen}', label: S.absencesWomen, accent: AppColors.danger),
          StatTile(icon: Icons.child_care_rounded, value: '${s.absencesChildren}', label: S.absencesChildren, accent: AppColors.danger),
        ]),
      ];
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: AppColors.deepGreen, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
      child: Stack(children: [
        IslamicPattern(color: AppColors.gold.withValues(alpha: 0.14)),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: Row(children: [
              const SchoolLogo(size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(S.welcome(name), style: AppText.welcome),
                  const SizedBox(height: 2),
                  Text(ArabicFormat.fullDate(DateTime.now()), style: const TextStyle(color: AppColors.gold, fontSize: 15, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Upcoming extends ConsumerWidget {
  const _Upcoming();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingSessionsProvider);
    final todayIso = IsoDate.fromDateTime(DateTime.now());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('الحصص القادمة'),
      AsyncBody<List<UpcomingSession>>(
        value: upcoming,
        builder: (list) => list.isEmpty
            ? const AppCard(child: Text('لا توجد حصص قادمة. حدّدي مواعيد أسبوعية للأفواج لتُنشأ الحصص تلقائياً.', style: AppText.statLabel))
            : Column(children: [
                for (final s in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SessionWorkspacePage(sessionId: s.id))),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(color: s.date == todayIso ? AppColors.emerald : AppColors.beige, borderRadius: BorderRadius.circular(12)),
                          child: Text(s.date == todayIso ? 'اليوم' : ArabicFormat.dayAndMonth(IsoDate.parse(s.date)),
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: s.date == todayIso ? AppColors.ivory : AppColors.emerald)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(s.groupName, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Directionality(textDirection: TextDirection.ltr, child: Text(ArabicFormat.timeRange(s.startMinutes, s.endMinutes), style: const TextStyle(color: AppColors.muted))),
                      ]),
                    ),
                  ),
              ]),
      ),
    ]);
  }
}

List<String> _keys() => MonthSeries.lastKeys(6, DateTime.now());
List<String> _labels(List<String> keys) => [for (final k in keys) MonthSeries.shortLabel(k)];

class _ProgressCharts extends ConsumerWidget {
  const _ProgressCharts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = _keys();
    List<double> series(bool mem) {
      final data = ref.watch(monthlyProgressProvider((memorization: mem, studentId: null))).value ?? const <MonthValue>[];
      return MonthSeries.align(keys, {for (final m in data) m.month: m.value});
    }

    return Column(children: [
      ChartCard(title: 'آيات جديدة محفوظة', child: BarsChart(labels: _labels(keys), series: [ChartSeries('حفظ', AppColors.success, series(true))])),
      const SizedBox(height: 12),
      ChartCard(title: 'آيات مراجَعة', child: BarsChart(labels: _labels(keys), series: [ChartSeries('مراجعة', AppColors.emerald, series(false))])),
    ]);
  }
}

class _AttendanceChart extends ConsumerWidget {
  const _AttendanceChart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = _keys();
    final data = ref.watch(attendanceTrendProvider).value ?? const <AttendanceTrendPoint>[];
    List<double> rates(StudentCategory c) => MonthSeries.align(keys, {for (final p in data.where((p) => p.category == c)) p.month: p.rate * 100});
    return ChartCard(
      title: 'نسبة الحضور %',
      child: BarsChart(
        labels: _labels(keys),
        maxValue: 100,
        series: [ChartSeries('النساء', AppColors.emerald, rates(StudentCategory.woman)), ChartSeries('الأطفال', AppColors.gold, rates(StudentCategory.child))],
      ),
    );
  }
}

class _FinanceOverview extends ConsumerWidget {
  const _FinanceOverview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = _keys();
    final income = ref.watch(incomeTrendProvider).value ?? const <MonthValue>[];
    final now = DateTime.now();
    final summary = ref.watch(paymentsSummaryProvider(DateTime(now.year, now.month, 1)));
    return Column(children: [
      AsyncBody<MonthSummary>(
        value: summary,
        builder: (s) => StatGrid(children: [
          StatTile(icon: Icons.account_balance_wallet_rounded, value: ArabicFormat.dzd(s.expected), label: 'المتوقع هذا الشهر'),
          StatTile(icon: Icons.savings_rounded, value: ArabicFormat.dzd(s.collected), label: 'المحصّل', accent: AppColors.success),
          StatTile(icon: Icons.hourglass_bottom_rounded, value: ArabicFormat.dzd(s.outstanding), label: 'المتبقي', accent: AppColors.warning),
        ]),
      ),
      const SizedBox(height: 12),
      ChartCard(
        title: 'المداخيل الشهرية (دج)',
        child: BarsChart(labels: _labels(keys), series: [ChartSeries('المداخيل', AppColors.goldDeep, MonthSeries.align(keys, {for (final m in income) m.month: m.value}))], format: (v) => v.round().toString()),
      ),
    ]);
  }
}

class _Recent extends ConsumerWidget {
  const _Recent();

  static IconData _icon(String kind) => switch (kind) {
        'memorization' => Icons.auto_stories_rounded,
        'revision' => Icons.replay_rounded,
        'payment' => Icons.payments_rounded,
        _ => Icons.person_add_alt_1_rounded,
      };

  static String _text(ActivityItem a) => switch (a.kind) {
        'memorization' => 'حفظ جديد: ${a.detail}',
        'revision' => 'مراجعة: ${a.detail}',
        'payment' => 'دفعة ${ArabicFormat.dzd(int.tryParse(a.detail) ?? 0)}',
        _ => 'تسجيل طالبة جديدة (${a.detail})',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentActivityProvider);
    return AsyncBody<List<ActivityItem>>(
      value: recent,
      builder: (list) => list.isEmpty
          ? const AppCard(child: Text('ستظهر هنا آخر عمليات الحفظ والمدفوعات والتسجيلات.', style: AppText.statLabel))
          : AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final a in list)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(radius: 16, backgroundColor: AppColors.beige, child: Icon(_icon(a.kind), size: 17, color: AppColors.emerald)),
                    title: Text(a.who, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_text(a)),
                    trailing: Text(ArabicFormat.dayAndMonth(a.at), style: AppText.statLabel.copyWith(fontSize: 11)),
                  ),
              ]),
            ),
    );
  }
}
