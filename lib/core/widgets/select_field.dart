import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class SelectOption<T> {
  const SelectOption(this.value, this.label, {this.subtitle});
  final T value;
  final String label;
  final String? subtitle;
}

/// Result wrapper: lets callers tell "cancelled" (null result) from "chose none" (value == null).
class PickResult<T> {
  const PickResult(this.value);
  final T? value;
}

/// Tap-to-choose field that opens a bottom sheet (nicer than a dropdown on phones, and independent
/// of DropdownButtonFormField API changes). With [allowClear] the teacher can pick "none".
class SelectField<T> extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.allowClear = false,
    this.clearLabel = 'بدون',
    this.errorText,
    this.enabled = true,
  });

  final String label;
  final List<SelectOption<T>> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final bool allowClear;
  final String clearLabel;
  final String? errorText;
  final bool enabled;

  String? get _currentLabel {
    for (final o in options) {
      if (o.value == value) return o.label;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showOptionSheet<T>(context, title: label, options: options, selected: value, allowClear: allowClear, clearLabel: clearLabel);
    if (picked != null) onChanged(picked.value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: enabled ? () => _open(context) : null,
          child: InputDecorator(
            decoration: AppTheme.input(label, suffixIcon: const Icon(Icons.expand_more_rounded)).copyWith(errorText: errorText),
            child: Text(_currentLabel ?? '—', style: TextStyle(color: _currentLabel == null ? AppColors.muted : AppColors.ink, fontSize: 16)),
          ),
        ),
      );
}

/// Bottom sheet with a list of options; returns null if dismissed.
Future<PickResult<T>?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SelectOption<T>> options,
  T? selected,
  bool allowClear = false,
  String clearLabel = 'بدون',
}) {
  return showModalBottomSheet<PickResult<T>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(title, style: AppText.sectionTitle)),
        if (allowClear)
          ListTile(
            title: Text(clearLabel, style: const TextStyle(color: AppColors.muted)),
            onTap: () => Navigator.pop(ctx, PickResult<T>(null)),
          ),
        for (final o in options)
          ListTile(
            title: Text(o.label, style: TextStyle(fontWeight: o.value == selected ? FontWeight.w800 : FontWeight.w500)),
            subtitle: o.subtitle == null ? null : Text(o.subtitle!),
            trailing: o.value == selected ? const Icon(Icons.check_rounded, color: AppColors.emerald) : null,
            onTap: () => Navigator.pop(ctx, PickResult<T>(o.value)),
          ),
      ]),
    ),
  );
}
