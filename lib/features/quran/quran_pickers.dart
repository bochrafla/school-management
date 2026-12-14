import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_search.dart';
import '../../core/utils/digits.dart';
import '../../data/models.dart';

/// Searchable surah list (by name, ignoring diacritics, or by number).
Future<SurahInfo?> showSurahPicker(BuildContext context, List<SurahInfo> surahs, {int? selectedId}) {
  return showModalBottomSheet<SurahInfo>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (ctx) => _SurahSheet(surahs: surahs, selectedId: selectedId),
  );
}

class _SurahSheet extends StatefulWidget {
  const _SurahSheet({required this.surahs, this.selectedId});
  final List<SurahInfo> surahs;
  final int? selectedId;

  @override
  State<_SurahSheet> createState() => _SurahSheetState();
}

class _SurahSheetState extends State<_SurahSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = Digits.toLatin(_query.trim());
    final shown = widget.surahs.where((s) => q.isEmpty || '${s.id}' == q || ArabicSearch.matches(s.name, q)).toList();
    final height = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: height,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: false,
              decoration: AppTheme.input('ابحثي عن سورة (بالاسم أو الرقم)').copyWith(prefixIcon: const Icon(Icons.search_rounded)),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? const Center(child: Text('لا توجد سورة بهذا الاسم'))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final s = shown[i];
                      return ListTile(
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.beige,
                          child: Text('${s.id}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.emerald)),
                        ),
                        title: Text('سورة ${s.name}', style: AppText.quranic.copyWith(fontSize: 20, height: 1.6)),
                        subtitle: Text('${s.ayahCount} آية'),
                        selected: s.id == widget.selectedId,
                        onTap: () => Navigator.pop(context, s),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Tappable field showing the chosen surah.
class SurahField extends StatelessWidget {
  const SurahField({super.key, required this.surahs, required this.value, required this.onChanged, this.label = 'السورة', this.errorText});
  final List<SurahInfo> surahs;
  final SurahInfo? value;
  final ValueChanged<SurahInfo> onChanged;
  final String label;
  final String? errorText;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await showSurahPicker(context, surahs, selectedId: value?.id);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: AppTheme.input(label, suffixIcon: const Icon(Icons.expand_more_rounded)).copyWith(errorText: errorText),
          child: Text(
            value == null ? '—' : 'سورة ${value!.name}  ·  ${value!.ayahCount} آية',
            style: TextStyle(fontSize: 16, color: value == null ? AppColors.muted : AppColors.ink),
          ),
        ),
      );
}

/// Number field with − / + buttons for an ayah number (1..[max]).
class AyahStepper extends StatefulWidget {
  const AyahStepper({super.key, required this.label, required this.value, required this.onChanged, this.max, this.errorText});
  final String label;
  final int? value;
  final int? max;
  final ValueChanged<int?> onChanged;
  final String? errorText;

  @override
  State<AyahStepper> createState() => _AyahStepperState();
}

class _AyahStepperState extends State<AyahStepper> {
  late final TextEditingController _c = TextEditingController(text: widget.value?.toString() ?? '');

  @override
  void didUpdateWidget(AyahStepper old) {
    super.didUpdateWidget(old);
    final text = widget.value?.toString() ?? '';
    if (_c.text != text && widget.value != int.tryParse(_c.text)) _c.text = text;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(int? v) {
    if (v != null) {
      if (v < 1) v = 1;
      if (widget.max != null && v > widget.max!) v = widget.max;
    }
    _c.text = v?.toString() ?? '';
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]'))],
        decoration: AppTheme.input(widget.label).copyWith(
          errorText: widget.errorText,
          prefixIcon: IconButton(
            tooltip: 'زيادة',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _set((widget.value ?? 0) + 1),
          ),
          suffixIcon: IconButton(
            tooltip: 'إنقاص',
            icon: const Icon(Icons.remove_circle_outline_rounded),
            onPressed: () => _set((widget.value ?? 2) - 1),
          ),
        ),
        onChanged: (v) => widget.onChanged(int.tryParse(Digits.toLatin(v))),
      );
}
