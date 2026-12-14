import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';

Color attendanceColor(AttendanceStatus s) => switch (s) {
      AttendanceStatus.present => AppColors.success,
      AttendanceStatus.absent => AppColors.danger,
      AttendanceStatus.excused => AppColors.warning,
    };

/// Records absent / excused with the optional reason category, reason and teacher notes.
Future<bool> showAttendanceSheet(BuildContext context, {required int sessionId, required RosterEntry entry, required AttendanceStatus initial}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => _AttendanceSheet(sessionId: sessionId, entry: entry, initial: initial),
  );
  return saved ?? false;
}

class _AttendanceSheet extends ConsumerStatefulWidget {
  const _AttendanceSheet({required this.sessionId, required this.entry, required this.initial});
  final int sessionId;
  final RosterEntry entry;
  final AttendanceStatus initial;

  @override
  ConsumerState<_AttendanceSheet> createState() => _AttendanceSheetState();
}

class _AttendanceSheetState extends ConsumerState<_AttendanceSheet> {
  late AttendanceStatus _status = widget.initial;
  late AbsenceReason? _code = widget.entry.reasonCode;
  late final _reason = TextEditingController(text: widget.entry.reason);
  late final _notes = TextEditingController(text: widget.entry.teacherNotes);
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await guarded<bool>(context, () async {
      await ref.read(sessionsRepositoryProvider).setAttendance(
            sessionId: widget.sessionId,
            studentId: widget.entry.studentId,
            status: _status,
            recordedBy: ref.read(currentTeacherProvider)?.id,
            reasonCode: _code,
            reason: _reason.text,
            teacherNotes: _notes.text,
          );
      return true;
    });
    if (!mounted) return;
    if (ok == true) {
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAbsence = _status != AttendanceStatus.present;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.entry.fullName, style: AppText.pageTitle),
          Text('${widget.entry.code} · ${widget.entry.category.label}', style: AppText.statLabel),
          const SizedBox(height: 14),
          SegmentedButton<AttendanceStatus>(
            segments: [for (final s in AttendanceStatus.values) ButtonSegment(value: s, label: Text(s.label))],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
          ),
          if (isAbsence) ...[
            const SizedBox(height: 16),
            const Text('سبب الغياب (اختياري)', style: AppText.sectionTitle),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final r in AbsenceReason.values)
                ChoiceChip(
                  label: Text(r.label),
                  selected: _code == r,
                  onSelected: (sel) => setState(() => _code = sel ? r : null),
                  selectedColor: AppColors.emerald,
                  labelStyle: TextStyle(color: _code == r ? AppColors.ivory : AppColors.ink),
                  showCheckmark: false,
                ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _reason, decoration: AppTheme.input('تفاصيل السبب (اختياري)')),
          ],
          const SizedBox(height: 12),
          TextField(controller: _notes, maxLines: 2, decoration: AppTheme.input('ملاحظات المعلمة (اختياري)')),
          if (_status == AttendanceStatus.absent) ...[
            const SizedBox(height: 8),
            const Pill('الغياب لا يغيّر حالة الاشتراك: الدفع مستقل عن الحضور', color: AppColors.muted, icon: Icons.info_outline_rounded),
          ],
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: attendanceColor(_status)),
            onPressed: _saving ? null : _save,
            child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('حفظ'),
          ),
        ]),
      ),
    );
  }
}
