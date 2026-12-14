import 'package:flutter/material.dart';

import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/pill.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';

Color statusColor(SessionStatus s) => switch (s) {
      SessionStatus.scheduled => AppColors.goldDeep,
      SessionStatus.inProgress => AppColors.warning,
      SessionStatus.completed => AppColors.success,
      SessionStatus.cancelled => AppColors.muted,
    };

class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.session, required this.onTap, this.showDate = false});
  final SessionRow session;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final cancelled = s.status == SessionStatus.cancelled;
    return AppCard(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 64,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: AppColors.beige, borderRadius: BorderRadius.circular(14)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(children: [
              Text(ArabicFormat.minutes(s.startMinutes), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.emerald)),
              const Icon(Icons.more_vert_rounded, size: 12, color: AppColors.muted),
              Text(ArabicFormat.minutes(s.endMinutes), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.groupName,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, decoration: cancelled ? TextDecoration.lineThrough : null)),
            if (showDate) Text(ArabicFormat.dayAndMonth(DateTime.parse(s.date)), style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              Pill(s.status.label, color: statusColor(s.status)),
              if (!cancelled) Pill('${s.markedCount}/${s.rosterCount} سُجّل حضورهن', color: AppColors.emerald, icon: Icons.fact_check_rounded),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
      ]),
    );
  }
}
