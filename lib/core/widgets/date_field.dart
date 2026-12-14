import 'package:flutter/material.dart';

import '../l10n/arabic_format.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/iso_date.dart';
import 'ui_helpers.dart';

/// Date input holding an ISO string ('YYYY-MM-DD') or null.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.allowClear = false,
    this.errorText,
    this.firstDate,
    this.lastDate,
    this.initialPickDate,
  });

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowClear;
  final String? errorText;
  final DateTime? firstDate, lastDate, initialPickDate;

  @override
  Widget build(BuildContext context) {
    DateTime? current;
    if (value != null && value!.length == 10) {
      try {
        current = IsoDate.parse(value!);
      } catch (_) {
        current = null;
      }
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await pickDate(context, current ?? initialPickDate ?? DateTime.now(), first: firstDate, last: lastDate);
        if (picked != null) onChanged(IsoDate.fromDateTime(picked));
      },
      child: InputDecorator(
        decoration: AppTheme.input(
          label,
          suffixIcon: allowClear && value != null
              ? IconButton(tooltip: 'مسح', icon: const Icon(Icons.close_rounded), onPressed: () => onChanged(null))
              : const Icon(Icons.calendar_month_rounded),
        ).copyWith(errorText: errorText),
        child: Text(current == null ? '—' : ArabicFormat.fullDate(current),
            style: TextStyle(fontSize: 16, color: current == null ? AppColors.muted : AppColors.ink)),
      ),
    );
  }
}
