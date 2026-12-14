import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/date_field.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';

/// Create a one-off session. Returns its id (or null if cancelled).
Future<int?> showSessionForm(BuildContext context, {DateTime? initialDate, int? groupId}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => _SessionForm(initialDate: initialDate ?? DateTime.now(), groupId: groupId),
  );
}

class _SessionForm extends ConsumerStatefulWidget {
  const _SessionForm({required this.initialDate, this.groupId});
  final DateTime initialDate;
  final int? groupId;

  @override
  ConsumerState<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends ConsumerState<_SessionForm> {
  late int? _groupId = widget.groupId;
  late String _date = IsoDate.fromDateTime(widget.initialDate);
  int _start = 8 * 60, _end = 12 * 60;
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_groupId == null) {
      showMessage(context, 'اختاري الفوج', error: true);
      return;
    }
    setState(() => _saving = true);
    final id = await guarded<int>(
      context,
      () => ref.read(sessionsRepositoryProvider).create(
            groupId: _groupId!,
            date: IsoDate.parse(_date),
            startMinutes: _start,
            endMinutes: _end,
            createdBy: ref.read(currentTeacherProvider)?.id,
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          ),
    );
    if (!mounted) return;
    if (id == null) {
      setState(() => _saving = false);
    } else {
      showMessage(context, 'تم إنشاء الحصة');
      Navigator.pop(context, id);
    }
  }

  Widget _time(String label, int minutes, ValueChanged<int> onPicked) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final m = await pickTimeMinutes(context, minutes);
          if (m != null) onPicked(m);
        },
        child: InputDecorator(
          decoration: AppTheme.input(label, suffixIcon: const Icon(Icons.schedule_rounded)),
          child: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.centerRight, child: Text(ArabicFormat.minutes(minutes), style: const TextStyle(fontSize: 16)))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('حصة جديدة', style: AppText.pageTitle),
          const SizedBox(height: 14),
          SelectField<int>(
            label: 'الفوج *',
            value: _groupId,
            options: [for (final g in groups) SelectOption(g.id, g.name, subtitle: '${g.memberCount} طالبة')],
            onChanged: (v) => setState(() => _groupId = v),
          ),
          const SizedBox(height: 12),
          DateField(label: 'التاريخ *', value: _date, onChanged: (v) => setState(() => _date = v ?? _date)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _time('البداية', _start, (m) => setState(() => _start = m))),
            const SizedBox(width: 12),
            Expanded(child: _time('النهاية', _end, (m) => setState(() => _end = m))),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _notes, decoration: AppTheme.input('ملاحظات (اختياري)')),
          const SizedBox(height: 8),
          const Text('تُضاف إلى قائمة الحصة الطالبات المنتسبات إلى الفوج في هذا التاريخ.', style: AppText.statLabel),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('إنشاء الحصة'),
          ),
        ]),
      ),
    );
  }
}
