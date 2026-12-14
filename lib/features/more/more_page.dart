import 'package:flutter/material.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../attendance/absence_report_page.dart';
import '../groups/groups_page.dart';
import '../payments/payments_page.dart';
import '../reports/reports_page.dart';
import '../settings/settings_page.dart';

/// Sections that are not in the bottom bar.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <_Item>[
      const _Item(S.navGroups, 'إدارة الأفواج ومواعيدها', Icons.diversity_3_rounded, GroupsPage()),
      const _Item(S.navAttendance, 'حضور وغياب النساء والأطفال', Icons.fact_check_rounded, AbsenceReportPage()),
      const _Item(S.navPayments, 'الاشتراكات الشهرية والوصولات', Icons.payments_rounded, PaymentsPage()),
      const _Item(S.navReports, 'تقارير PDF و Excel', Icons.assessment_rounded, ReportsPage()),
      const _Item(S.navSettings, 'الملف الشخصي والاشتراكات والنسخ الاحتياطي', Icons.settings_rounded, SettingsPage()),
    ];
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Padding(padding: EdgeInsets.only(bottom: 12, top: 4), child: Text(S.navMore, style: AppText.pageTitle)),
        for (final item in items) ...[
          AppCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => item.page)),
            child: Row(children: [
              Container(width: 44, height: 44, decoration: const BoxDecoration(color: AppColors.beige, shape: BoxShape.circle), child: Icon(item.icon, color: AppColors.emerald)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), Text(item.subtitle, style: AppText.statLabel)])),
              const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
            ]),
          ),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}

class _Item {
  const _Item(this.title, this.subtitle, this.icon, this.page);
  final String title, subtitle;
  final IconData icon;
  final Widget page;
}
