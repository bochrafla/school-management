import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Rounded surface used everywhere (own widget so it does not depend on CardTheme API changes).
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: AppColors.beige)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}
