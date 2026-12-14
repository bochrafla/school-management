import 'package:flutter/material.dart';

import '../l10n/arabic_format.dart';
import '../theme/app_colors.dart';

/// "‹ ديسمبر 2026 ›" month switcher. In RTL the previous month is on the right.
class MonthNavigator extends StatelessWidget {
  const MonthNavigator({super.key, required this.month, required this.onChanged});
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    return Row(children: [
      IconButton(
        tooltip: 'الشهر السابق',
        icon: const Icon(Icons.chevron_right_rounded, color: AppColors.emerald),
        onPressed: () => onChanged(DateTime(month.year, month.month - 1, 1)),
      ),
      Expanded(
        child: TextButton(
          onPressed: isCurrent ? null : () => onChanged(DateTime(now.year, now.month, 1)),
          child: Text('${ArabicFormat.months[month.month - 1]} ${month.year}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.emerald)),
        ),
      ),
      IconButton(
        tooltip: 'الشهر التالي',
        icon: const Icon(Icons.chevron_left_rounded, color: AppColors.emerald),
        onPressed: () => onChanged(DateTime(month.year, month.month + 1, 1)),
      ),
    ]);
  }
}
