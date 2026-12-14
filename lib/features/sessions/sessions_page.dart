import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/calendar_math.dart';
import '../../domain/enums.dart';
import 'session_card.dart';
import 'session_form_sheet.dart';
import 'session_workspace_page.dart';

enum _Mode { day, week, month }

class SessionsPage extends ConsumerStatefulWidget {
  const SessionsPage({super.key});

  @override
  ConsumerState<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends ConsumerState<SessionsPage> {
  _Mode _mode = _Mode.day;
  DateTime _focus = CalendarMath.dateOnly(DateTime.now());
  int? _groupId;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    // Recurring weekly schedules are materialised automatically (idempotent).
    Future.microtask(() async {
      final now = DateTime.now();
      try {
        await ref.read(sessionsRepositoryProvider).generateRecurring(
              DateTime(now.year, now.month, now.day - 7),
              DateTime(now.year, now.month, now.day + 56),
              createdBy: ref.read(currentTeacherProvider)?.id,
            );
      } catch (_) {/* nothing to generate / will retry next time */}
    });
  }

  (DateTime, DateTime) get _range {
    switch (_mode) {
      case _Mode.day:
        return (_focus, DateTime(_focus.year, _focus.month, _focus.day + 1));
      case _Mode.week:
        final s = CalendarMath.weekStart(_focus);
        return (s, DateTime(s.year, s.month, s.day + 7));
      case _Mode.month:
        return (DateTime(_focus.year, _focus.month, 1), DateTime(_focus.year, _focus.month + 1, 1));
    }
  }

  void _step(int dir) => setState(() {
        switch (_mode) {
          case _Mode.day:
            _focus = DateTime(_focus.year, _focus.month, _focus.day + dir);
          case _Mode.week:
            _focus = DateTime(_focus.year, _focus.month, _focus.day + 7 * dir);
          case _Mode.month:
            _focus = DateTime(_focus.year, _focus.month + dir, 1);
        }
      });

  String get _title {
    switch (_mode) {
      case _Mode.day:
        return ArabicFormat.fullDate(_focus);
      case _Mode.week:
        final r = _range;
        return '${ArabicFormat.dayAndMonth(r.$1)} ← ${ArabicFormat.dayAndMonth(DateTime(r.$2.year, r.$2.month, r.$2.day - 1))}';
      case _Mode.month:
        return '${ArabicFormat.months[_focus.month - 1]} ${_focus.year}';
    }
  }

  bool _passes(SessionRow s, String todayIso) => switch (_filter) {
        'upcoming' => (s.status == SessionStatus.scheduled || s.status == SessionStatus.inProgress) && s.date.compareTo(todayIso) >= 0,
        'completed' => s.status == SessionStatus.completed,
        'cancelled' => s.status == SessionStatus.cancelled,
        _ => true,
      };

  void _open(SessionRow s) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SessionWorkspacePage(sessionId: s.id)));

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final sessions = ref.watch(sessionsRangeProvider(SessionQuery(range.$1, range.$2, groupId: _groupId)));
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    final todayIso = IsoDate.fromDateTime(DateTime.now());

    return Scaffold(
      appBar: appBar('الحصص'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSessionForm(context, initialDate: _focus, groupId: _groupId),
        icon: const Icon(Icons.add_rounded),
        label: const Text('حصة جديدة'),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.ivory,
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<_Mode>(
            segments: const [
              ButtonSegment(value: _Mode.day, label: Text('يوم')),
              ButtonSegment(value: _Mode.week, label: Text('أسبوع')),
              ButtonSegment(value: _Mode.month, label: Text('شهر')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
        ),
        Row(children: [
          IconButton(tooltip: 'السابق', icon: const Icon(Icons.chevron_right_rounded, color: AppColors.emerald), onPressed: () => _step(-1)),
          Expanded(child: Center(child: Text(_title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.emerald), textAlign: TextAlign.center))),
          TextButton(onPressed: () => setState(() => _focus = CalendarMath.dateOnly(DateTime.now())), child: const Text('اليوم')),
          IconButton(tooltip: 'التالي', icon: const Icon(Icons.chevron_left_rounded, color: AppColors.emerald), onPressed: () => _step(1)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(children: [
            ChoiceRow<String>(
              options: const [('all', 'الكل'), ('upcoming', 'القادمة'), ('completed', 'المكتملة'), ('cancelled', 'الملغاة')],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
            if (groups.length > 1) ...[
              const SizedBox(height: 8),
              SelectField<int>(
                label: 'الفوج',
                value: _groupId,
                allowClear: true,
                clearLabel: 'كل الأفواج',
                options: [for (final g in groups) SelectOption(g.id, g.name)],
                onChanged: (v) => setState(() => _groupId = v),
              ),
            ],
          ]),
        ),
        Expanded(
          child: AsyncBody<List<SessionRow>>(
            value: sessions,
            builder: (all) {
              final list = all.where((s) => _passes(s, todayIso)).toList();
              switch (_mode) {
                case _Mode.day:
                  return _DayList(sessions: list, empty: 'لا توجد حصص في هذا اليوم', onOpen: _open);
                case _Mode.week:
                  return _WeekList(days: CalendarMath.weekDays(_focus), sessions: list, onOpen: _open, todayIso: todayIso);
                case _Mode.month:
                  final selectedIso = IsoDate.fromDateTime(_focus);
                  return Column(children: [
                    _MonthGrid(
                      month: _focus,
                      sessions: all,
                      selected: _focus,
                      onSelect: (d) => setState(() => _focus = d),
                    ),
                    const Divider(height: 1),
                    Expanded(child: _DayList(sessions: list.where((s) => s.date == selectedIso).toList(), empty: 'لا توجد حصص في ${ArabicFormat.dayAndMonth(_focus)}', onOpen: _open)),
                  ]);
              }
            },
          ),
        ),
      ]),
    );
  }
}

class _DayList extends StatelessWidget {
  const _DayList({required this.sessions, required this.empty, required this.onOpen});
  final List<SessionRow> sessions;
  final String empty;
  final ValueChanged<SessionRow> onOpen;

  @override
  Widget build(BuildContext context) => sessions.isEmpty
      ? EmptyState(icon: Icons.event_available_rounded, title: empty, subtitle: 'يمكنك إنشاء حصة بالزر أدناه، أو تحديد مواعيد أسبوعية للفوج من صفحة الفوج')
      : ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          itemCount: sessions.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => SessionCard(session: sessions[i], onTap: () => onOpen(sessions[i])),
        );
}

class _WeekList extends StatelessWidget {
  const _WeekList({required this.days, required this.sessions, required this.onOpen, required this.todayIso});
  final List<DateTime> days;
  final List<SessionRow> sessions;
  final ValueChanged<SessionRow> onOpen;
  final String todayIso;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
        for (final d in days) ...[
          Builder(builder: (_) {
            final iso = IsoDate.fromDateTime(d);
            final items = sessions.where((s) => s.date == iso).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 6),
                child: Row(children: [
                  Text(ArabicFormat.dayAndMonth(d), style: AppText.sectionTitle),
                  if (iso == todayIso) ...[const SizedBox(width: 8), const Pill('اليوم', color: AppColors.goldDeep, filled: true)],
                ]),
              ),
              if (items.isEmpty) const Text('—', style: TextStyle(color: AppColors.muted)),
              for (final s in items) Padding(padding: const EdgeInsets.only(bottom: 8), child: SessionCard(session: s, onTap: () => onOpen(s))),
            ]);
          }),
        ],
      ]);
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.sessions, required this.selected, required this.onSelect});
  final DateTime month, selected;
  final List<SessionRow> sessions;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final s in sessions) {
      counts[s.date] = (counts[s.date] ?? 0) + 1;
    }
    final grid = CalendarMath.monthGrid(month);
    final header = CalendarMath.weekDays(DateTime(2026, 11, 28)); // any Saturday-start week, only for names
    final todayIso = IsoDate.fromDateTime(DateTime.now());
    final selectedIso = IsoDate.fromDateTime(selected);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(children: [
        Row(children: [
          for (final d in header)
            Expanded(child: Center(child: Text(ArabicFormat.weekday(d), style: const TextStyle(fontSize: 10, color: AppColors.muted, fontWeight: FontWeight.w700)))),
        ]),
        const SizedBox(height: 4),
        for (final week in grid)
          Row(children: [
            for (final day in week)
              Expanded(
                child: day == null
                    ? const SizedBox(height: 44)
                    : Builder(builder: (_) {
                        final iso = IsoDate.fromDateTime(day);
                        final n = counts[iso] ?? 0;
                        final isSel = iso == selectedIso;
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelect(day),
                          child: Container(
                            height: 44,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: isSel ? AppColors.emerald : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: iso == todayIso && !isSel ? Border.all(color: AppColors.gold, width: 1.5) : null,
                            ),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text('${day.day}', style: TextStyle(fontWeight: FontWeight.w700, color: isSel ? AppColors.ivory : AppColors.ink)),
                              if (n > 0)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 5),
                                  decoration: BoxDecoration(color: isSel ? AppColors.gold : AppColors.emerald, borderRadius: BorderRadius.circular(8)),
                                  child: Text('$n', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: isSel ? AppColors.deepGreen : AppColors.ivory)),
                                ),
                            ]),
                          ),
                        );
                      }),
              ),
          ]),
      ]),
    );
  }
}
