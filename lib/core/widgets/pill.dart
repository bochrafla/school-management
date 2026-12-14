import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Small rounded label (status, category, level).
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = AppColors.emerald, this.filled = false, this.icon});
  final String text;
  final Color color;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: filled ? Colors.white : color), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: filled ? Colors.white : color)),
        ]),
      );
}

/// Row of single-choice chips (filters).
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (v, label) in options)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: v == value,
                onSelected: (_) => onChanged(v),
                selectedColor: AppColors.emerald,
                labelStyle: TextStyle(color: v == value ? AppColors.ivory : AppColors.ink, fontWeight: FontWeight.w600),
                backgroundColor: AppColors.card,
                side: const BorderSide(color: AppColors.beige),
                showCheckmark: false,
              ),
            ),
        ]),
      );
}
