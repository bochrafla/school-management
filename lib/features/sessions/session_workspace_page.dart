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
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../data/repositories/sessions_repository.dart';
import '../../domain/enums.dart';
import '../groups/student_picker_sheet.dart';
import '../progress/progress_entry_sheet.dart';
import 'attendance_sheet.dart';
import 'session_card.dart';

/// The teacher's working screen for one session: attendance, then memorization + revision per student,
/// with a live "progress recorded" indicator.
class SessionWorkspacePage extends ConsumerStatefulWidget {
  const SessionWorkspacePage({super.key, required this.sessionId});
  final int sessionId;

  @override
  ConsumerState<SessionWorkspacePage> createState() => _SessionWorkspacePageState();
}

class _SessionWorkspacePageState extends ConsumerState<SessionWorkspacePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      // pick up students who joined the group after the roster was created (never removes anyone)
      final s = await ref.read(sessionDetailProvider(widget.sessionId).future);
      if (s != null && s.status != SessionStatus.completed && s.status != SessionStatus.cancelled) {
        await ref.read(sessionsRepositoryProvider).syncRoster(widget.sessionId);
      }
    });
  }

  SessionsRepository get _repo => ref.read(sessionsRepositoryProvider);

  Future<void> _complete(List<RosterEntry> entries) async {
    final unmarked = entries.where((e) => e.attendance == null).length;
    if (unmarked > 0) {
      showMessage(context, 'لم يُسجَّل حضور أو غياب $unmarked طالبة بعد', error: true);
      return;
    }
    final pending = entries.where((e) => e.attendance == AttendanceStatus.present && !e.isDone).length;
    if (pending > 0) {
      final ok = await confirm(context, title: 'إنهاء الحصة', message: 'يوجد $pending طالبة حاضرة لم يُسجَّل لها حفظ ولا مراجعة. هل تريدين إنهاء الحصة؟', confirmLabel: 'إنهاء');
      if (!ok || !mounted) return;
    }
    final done = await guarded<bool>(context, () async {
      await _repo.complete(widget.sessionId);
      return true;
    });
    if (done == true && mounted) showMessage(context, 'تم إنهاء الحصة');
  }

  void _openProgress(SessionDetail s, RosterEntry e) =>
      showProgressEntry(context, sessionId: s.id, sessionDate: s.date, studentId: e.studentId);

  Future<void> _setAttendance(RosterEntry e, AttendanceStatus status) async {
    if (status == AttendanceStatus.present) {
      await guarded(context, () => _repo.setAttendance(sessionId: widget.sessionId, studentId: e.studentId, status: status, recordedBy: ref.read(currentTeacherProvider)?.id));
    } else {
      await showAttendanceSheet(context, sessionId: widget.sessionId, entry: e, initial: status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(sessionDetailProvider(widget.sessionId));
    final roster = ref.watch(rosterProvider(widget.sessionId));

    return AsyncBody<SessionDetail?>(
      value: detail,
      builder: (s) {
        if (s == null) return Scaffold(appBar: appBar('الحصة'), body: const EmptyState(icon: Icons.event_busy_rounded, title: 'الحصة غير موجودة'));
        final locked = s.status == SessionStatus.cancelled;
        final entries = roster.value ?? const <RosterEntry>[];
        final marked = entries.where((e) => e.attendance != null).length;
        final done = entries.where((e) => e.isDone).length;
        final firstPending = entries.where((e) => e.attendance == AttendanceStatus.present && !e.isDone).toList();

        return Scaffold(
          appBar: appBar('حصة ${s.groupName}', actions: [
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'add') {
                  final picked = await showStudentPicker(context, excludeIds: {for (final e in entries) e.studentId}, title: 'إضافة طالبة إلى هذه الحصة');
                  if (picked != null && context.mounted) await guarded(context, () => _repo.addToRoster(s.id, picked.id));
                } else if (v == 'cancel') {
                  final ok = await confirm(context, title: 'إلغاء الحصة', message: 'ستُعلَّم الحصة «ملغاة» ولن تُحتسب في الإحصائيات.', confirmLabel: 'إلغاء الحصة', destructive: true);
                  if (ok && context.mounted) await guarded(context, () => _repo.cancel(s.id));
                } else if (v == 'reopen') {
                  await guarded(context, () => _repo.reopen(s.id));
                }
              },
              itemBuilder: (_) => [
                if (!locked) const PopupMenuItem(value: 'add', child: Text('إضافة طالبة إلى الحصة')),
                if (s.status == SessionStatus.completed || locked) const PopupMenuItem(value: 'reopen', child: Text('إعادة فتح الحصة')),
                if (!locked) const PopupMenuItem(value: 'cancel', child: Text('إلغاء الحصة')),
              ],
            ),
          ]),
          body: AsyncBody<List<RosterEntry>>(
            value: roster,
            builder: (list) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(ArabicFormat.dayAndMonth(IsoDate.parse(s.date)), style: AppText.sectionTitle)),
                    Pill(s.status.label, color: statusColor(s.status), filled: true),
                  ]),
                  Directionality(textDirection: TextDirection.ltr, child: Text(ArabicFormat.timeRange(s.startMinutes, s.endMinutes), style: const TextStyle(color: AppColors.muted))),
                  const SizedBox(height: 12),
                  _Progress(label: 'الحضور والغياب', value: marked, total: list.length),
                  const SizedBox(height: 8),
                  _Progress(label: 'اكتمال التسجيل', value: done, total: list.length),
                ]),
              ),
              const SizedBox(height: 12),
              if (locked)
                const AppCard(child: Row(children: [Icon(Icons.block_rounded, color: AppColors.muted), SizedBox(width: 10), Expanded(child: Text('هذه الحصة ملغاة. أعيدي فتحها من القائمة لتعديلها.'))]))
              else ...[
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: list.isEmpty || marked == list.length ? null : () => guarded(context, () => _repo.markAllPresent(s.id, recordedBy: ref.read(currentTeacherProvider)?.id)),
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('الجميع حاضرات'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: firstPending.isEmpty ? null : () => _openProgress(s, firstPending.first),
                      icon: const Icon(Icons.auto_stories_rounded),
                      label: const Text('سجّلي الحفظ'),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                if (s.status == SessionStatus.completed)
                  const Pill('الحصة مكتملة (يمكن تعديل التسجيلات)', color: AppColors.success, icon: Icons.check_circle_rounded)
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.goldDeep, minimumSize: const Size.fromHeight(48)),
                    onPressed: list.isEmpty ? null : () => _complete(list),
                    icon: const Icon(Icons.flag_rounded),
                    label: const Text('إنهاء الحصة'),
                  ),
              ],
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 24), child: EmptyState(icon: Icons.groups_rounded, title: 'لا توجد طالبات في هذه الحصة', subtitle: 'أضيفي طالبات إلى الفوج، أو أضيفيهن مباشرة من القائمة أعلاه'))
              else
                for (final e in list)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: _RosterTile(
                      entry: e,
                      locked: locked,
                      onAttendance: (st) => _setAttendance(e, st),
                      onProgress: () => _openProgress(s, e),
                    ),
                  ),
            ]),
          ),
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.label, required this.value, required this.total});
  final String label;
  final int value, total;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: AppText.statLabel)),
          Text('$value / $total', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.emerald)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: total == 0 ? 0 : value / total, minHeight: 8, backgroundColor: AppColors.beige, color: value == total && total > 0 ? AppColors.success : AppColors.emerald),
        ),
      ]);
}

class _RosterTile extends StatelessWidget {
  const _RosterTile({required this.entry, required this.locked, required this.onAttendance, required this.onProgress});
  final RosterEntry entry;
  final bool locked;
  final ValueChanged<AttendanceStatus> onAttendance;
  final VoidCallback onProgress;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(e.isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: e.isDone ? AppColors.success : AppColors.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text('${e.code} · ${e.category.label}', style: AppText.statLabel),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final st in AttendanceStatus.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: _AttButton(status: st, selected: e.attendance == st, onTap: locked ? null : () => onAttendance(st)),
              ),
            ),
        ]),
        if (e.attendance == AttendanceStatus.present) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                if (e.memorizationCount > 0) Pill('حفظ × ${e.memorizationCount}', color: AppColors.success, icon: Icons.auto_stories_rounded),
                if (e.revisionCount > 0) Pill('مراجعة × ${e.revisionCount}', color: AppColors.emerald, icon: Icons.replay_rounded),
                if (!e.isDone) const Pill('لم يُسجَّل الحفظ بعد', color: AppColors.warning),
              ]),
            ),
            if (!locked) TextButton.icon(onPressed: onProgress, icon: const Icon(Icons.edit_note_rounded), label: Text(e.isDone ? 'إضافة' : 'تسجيل')),
          ]),
        ] else if (e.attendance != null) ...[
          const SizedBox(height: 6),
          Text(
            [if (e.reasonCode != null) e.reasonCode!.label, if (e.reason != null) e.reason!].join(': ').isEmpty ? 'لا حاجة لتسجيل الحفظ' : [if (e.reasonCode != null) e.reasonCode!.label, if (e.reason != null) e.reason!].join(': '),
            style: AppText.statLabel,
          ),
        ],
      ]),
    );
  }
}

class _AttButton extends StatelessWidget {
  const _AttButton({required this.status, required this.selected, required this.onTap});
  final AttendanceStatus status;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = attendanceColor(status);
    return Semantics(
      button: true,
      selected: selected,
      label: status.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : color.withValues(alpha: 0.35)),
          ),
          child: Text(status.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: selected ? Colors.white : color)),
        ),
      ),
    );
  }
}
