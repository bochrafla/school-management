import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Numeric keypad + dots. Kept LTR on purpose: digit positions must not mirror in RTL.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.length,
    required this.maxLength,
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    this.enabled = true,
  });

  final int length;
  final int maxLength;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < maxLength; i++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < length ? AppColors.emerald : Colors.transparent,
                    border: Border.all(color: AppColors.emerald, width: 1.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _key(d)]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _iconKey(Icons.backspace_outlined, 'حذف', onBackspace),
            _key('0'),
            _iconKey(Icons.check_rounded, 'تأكيد', onSubmit, filled: true),
          ]),
        ],
      ),
    );
  }

  Widget _key(String digit) => _Round(
        onTap: enabled ? () => onDigit(digit) : null,
        semantics: digit,
        child: Text(digit, style: const TextStyle(fontFamily: AppFonts.ui, fontSize: 26, fontWeight: FontWeight.w600)),
      );

  Widget _iconKey(IconData icon, String label, VoidCallback onTap, {bool filled = false}) => _Round(
        onTap: enabled ? onTap : null,
        semantics: label,
        filled: filled,
        child: Icon(icon, size: 26, color: filled ? AppColors.ivory : AppColors.emerald),
      );
}

class _Round extends StatelessWidget {
  const _Round({required this.child, required this.onTap, required this.semantics, this.filled = false});
  final Widget child;
  final VoidCallback? onTap;
  final String semantics;
  final bool filled;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          button: true,
          label: semantics,
          excludeSemantics: true,
          child: Material(
            color: filled ? AppColors.emerald : AppColors.card,
            shape: const CircleBorder(side: BorderSide(color: AppColors.beige)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 68, height: 68, child: Center(child: child)),
            ),
          ),
        ),
      );
}
