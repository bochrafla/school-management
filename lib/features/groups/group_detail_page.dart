import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../reports/export_sheet.dart';
import '../students/student_detail_page.dart';
import 'groups_page.dart';
import 'student_picker_sheet.dart';

class GroupDetailPage extends ConsumerWidget {
  const GroupDetailPage({super.key, required this.groupId});
  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(groupId));
    return AsyncBody<GroupRow?>(
      value: group,
      builder: (g) {
        if (g == null) return Scaffold(appBar: appBar('الفوج'), body: const EmptyState(icon: Icons.search_off_rounded, title: 'الفوج غير موجود'));
        return Scaffold(
          appBar: appBar(g.name, actions: [
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(context, ref, g, v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('تعديل الاسم والوصف')),
                PopupMenuItem(value: 'report', child: Text('تقرير الفوج (PDF / Excel)')),
                PopupMenuItem(value: 'archive', child: Text('أرشفة الفوج')),
              ],
            ),
          ]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addMember(context, ref, g),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('إضافة طالبة'),
            backgroundColor: AppColors.emerald,
            foregroundColor: AppColors.ivory,
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 96), children: [
            if (g.description != null) Text(g.description!, style: AppText.statLabel),
            const SectionTitle('مواعيد الحصص الأسبوعية'),
            _Schedules(groupId: groupId),
            const SectionTitle('الطالبات'),
            _Members(groupId: groupId),
          ]),
        );
      },
    );
  }

  Future<void> _onMenu(BuildContext context, WidgetRef ref, GroupRow g, String action) async {
    switch (action) {
      case 'rename':
        await showGroupEditor(context, ref, group: g);
      case 'report':
        await showExportSheet(context, ref, () => ref.read(reportsRepositoryProvider).groupReport(g.id, g.name, DateTime(DateTime.now().year, DateTime.now().month, 1)));
      case 'archive':
        final ok = await confirm(context, title: 'أرشفة الفوج', message: 'سيختفي الفوج من القوائم وتبقى حصصه وسجلاته محفوظة.', confirmLabel: 'أرشفة', destructive: true);
        if (!ok || !context.mounted) return;
        final done = await guarded<bool>(context, () async {
          await ref.read(groupsRepositoryProvider).archive(g.id);
          return true;
        });
        if (done == true && context.mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _addMember(BuildContext context, WidgetRef ref, GroupRow g) async {
    final members = ref.read(groupMembersProvider(groupId)).value ?? const <MemberRow>[];
    final picked = await showStudentPicker(context, excludeIds: {for (final m in members) m.id}, title: 'إضافة طالبة إلى ${g.name}');
    if (picked == null || !context.mounted) return;
    if (picked.groupName != null) {
      final ok = await confirm(context, title: 'نقل الطالبة', message: '${picked.fullName} في فوج «${picked.groupName}». هل تريدين نقلها إلى «${g.name}»؟ يبقى سجل انتمائها السابق محفوظاً.', confirmLabel: 'نقل');
      if (!ok || !context.mounted) return;
    }
    await guarded(context, () => ref.read(groupsRepositoryProvider).moveStudent(picked.id, g.id));
  }
}

class _Schedules extends ConsumerWidget {
  const _Schedules({required this.groupId});
  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(groupSchedulesProvider(groupId));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AsyncBody<List<ScheduleItem>>(
          value: schedules,
          builder: (items) => items.isEmpty
              ? const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('لم تُحدَّد مواعيد بعد. أضيفي يوماً وساعات الحصة لتُنشأ الحصص تلقائياً كل أسبوع.', style: AppText.statLabel))
              : Column(children: [
                  for (final s in items)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.repeat_rounded, color: AppColors.emerald),
                      title: Text('كل ${ArabicFormat.weekdays[s.weekday - 1]}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(ArabicFormat.timeRange(s.startMinutes, s.endMinutes)),
                      trailing: IconButton(
                        tooltip: 'إيقاف هذا الموعد',
                        icon: const Icon(Icons.close_rounded, color: AppColors.danger),
                        onPressed: () async {
                          final ok = await confirm(context, title: 'إيقاف الموعد', message: 'ستتوقف الحصص الجديدة عن الإنشاء لهذا الموعد. تبقى الحصص السابقة كما هي.', confirmLabel: 'إيقاف', destructive: true);
                          if (ok && context.mounted) await guarded(context, () => ref.read(groupsRepositoryProvider).removeSchedule(s.id));
                        },
                      ),
                    ),
                ]),
        ),
        Wrap(spacing: 8, children: [
          OutlinedButton.icon(onPressed: () => _addSchedule(context, ref), icon: const Icon(Icons.add_rounded), label: const Text('إضافة موعد')),
          OutlinedButton.icon(
            onPressed: () async {
              final from = DateTime.now();
              final created = await guarded<int>(context, () => ref.read(sessionsRepositoryProvider).generateRecurring(from, DateTime(from.year, from.month, from.day + 56), createdBy: ref.read(currentTeacherProvider)?.id));
              if (created != null && context.mounted) showMessage(context, created == 0 ? 'الحصص القادمة منشأة مسبقاً' : 'تم إنشاء $created حصة للأسابيع الثمانية القادمة');
            },
            icon: const Icon(Icons.event_repeat_rounded),
            label: const Text('إنشاء حصص 8 أسابيع'),
          ),
        ]),
      ]),
    );
  }

  Future<void> _addSchedule(BuildContext context, WidgetRef ref) async {
    var weekday = DateTime.friday;
    var start = 8 * 60, end = 12 * 60;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('موعد أسبوعي جديد'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SelectField<int>(
                label: 'اليوم',
                value: weekday,
                options: [for (var d = 1; d <= 7; d++) SelectOption(d, ArabicFormat.weekdays[d - 1])],
                onChanged: (v) => setState(() => weekday = v ?? weekday),
              ),
              const SizedBox(height: 12),
              _TimeTile(label: 'بداية الحصة', minutes: start, onTap: () async {
                final m = await pickTimeMinutes(ctx, start);
                if (m != null) setState(() => start = m);
              }),
              const SizedBox(height: 12),
              _TimeTile(label: 'نهاية الحصة', minutes: end, onTap: () async {
                final m = await pickTimeMinutes(ctx, end);
                if (m != null) setState(() => end = m);
              }),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () async {
                final ok = await guarded<bool>(ctx, () async {
                  await ref.read(groupsRepositoryProvider).addSchedule(groupId: groupId, weekday: weekday, startMinutes: start, endMinutes: end);
                  return true;
                });
                if (ok == true && ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && context.mounted) {
      // materialise the new rule right away so it shows up in the calendar
      final from = DateTime.now();
      await guarded<int>(context, () => ref.read(sessionsRepositoryProvider).generateRecurring(from, DateTime(from.year, from.month, from.day + 56), createdBy: ref.read(currentTeacherProvider)?.id));
    }
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.label, required this.minutes, required this.onTap});
  final String label;
  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: InputDecorator(
          decoration: AppTheme.input(label, suffixIcon: const Icon(Icons.schedule_rounded)),
          child: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerRight, child: Text(ArabicFormat.minutes(minutes), style: const TextStyle(fontSize: 16)))),
        ),
      );
}

class _Members extends ConsumerWidget {
  const _Members({required this.groupId});
  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(groupMembersProvider(groupId));
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    return AsyncBody<List<MemberRow>>(
      value: members,
      builder: (list) => list.isEmpty
          ? const AppCard(child: Text('لا توجد طالبات في هذا الفوج بعد', style: AppText.statLabel))
          : Column(children: [
              for (final m in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentDetailPage(studentId: m.id))),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${m.code}  ·  منذ ${m.joinedOn}', style: AppText.statLabel),
                        ]),
                      ),
                      Pill(m.category.label, color: m.category == StudentCategory.woman ? AppColors.emerald : AppColors.goldDeep),
                      PopupMenuButton<int>(
                        tooltip: 'نقل أو إخراج',
                        onSelected: (target) async {
                          if (target == -1) {
                            final ok = await confirm(context, title: 'إخراج من الفوج', message: 'ستصبح ${m.fullName} بلا فوج. يبقى سجل انتمائها محفوظاً.', confirmLabel: 'إخراج', destructive: true);
                            if (ok && context.mounted) await guarded(context, () => ref.read(groupsRepositoryProvider).moveStudent(m.id, null));
                          } else {
                            await guarded(context, () => ref.read(groupsRepositoryProvider).moveStudent(m.id, target));
                          }
                        },
                        itemBuilder: (_) => [
                          for (final g in groups.where((g) => g.id != groupId)) PopupMenuItem(value: g.id, child: Text('نقل إلى ${g.name}')),
                          const PopupMenuItem(value: -1, child: Text('إخراج من الفوج')),
                        ],
                      ),
                    ]),
                  ),
                ),
            ]),
    );
  }
}
