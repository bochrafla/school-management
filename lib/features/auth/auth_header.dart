import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/islamic_pattern.dart';
import '../../core/widgets/school_logo.dart';

/// Deep-green hero with the logo, used on the setup and lock screens.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, this.subtitle});
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(children: [
        IslamicPattern(color: AppColors.gold.withValues(alpha: 0.14)),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            child: Column(children: [
              const SchoolLogo(size: 84),
              const SizedBox(height: 10),
              Text(S.appName, style: AppText.welcome.copyWith(fontSize: 28)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.beige, fontSize: 14, height: 1.6)),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
