import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../sessions/session_card.dart';
import '../sessions/session_workspace_page.dart';
import '../students/student_detail_page.dart';

/// "الحفظ والمراجعة" tab: jump into today's sessions, and see the latest records school-wide.
class ProgressPage extends ConsumerStatefulWidget {
  const ProgressPage({super.key});

  @override
  ConsumerState<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends ConsumerState<ProgressPage> {
  String _kind = 'all';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sessions = ref.watch(sessionsRangeProvider(SessionQuery(today, DateTime(today.year, today.month, today.day + 1))));
    final recent = ref.watch(recentProgressProvider(_kind));

    return Scaffold(
      appBar: appBar('الحفظ والمراجعة'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        const SectionTitle('حصص اليوم'),
        AsyncBody<List<SessionRow>>(
          value: sessions,
          builder: (list) {
            final open = list.where((s) => s.status.name != 'cancelled').toList();
            if (open.isEmpty) return const AppCard(child: Text('لا توجد حصص اليوم. افتحي قسم «الحصص» لإنشاء حصة.', style: AppText.statLabel));
            return Column(children: [
              for (final s in open)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SessionCard(session: s, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SessionWorkspacePage(sessionId: s.id)))),
                ),
            ]);
          },
        ),
        const SectionTitle('آخر التسجيلات'),
        ChoiceRow<String>(options: const [('all', 'الكل'), ('memorization', 'الحفظ'), ('revision', 'المراجعة')], value: _kind, onChanged: (v) => setState(() => _kind = v)),
        const SizedBox(height: 10),
        AsyncBody<List<RecentProgress>>(
          value: recent,
          builder: (list) => list.isEmpty
              ? const AppCard(child: Text('لا توجد تسجيلات بعد. تُسجَّل من داخل الحصة بعد تحديد الحضور.', style: AppText.statLabel))
              : Column(children: [
                  for (final r in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentDetailPage(studentId: r.studentId))),
                        child: Row(children: [
                          Icon(r.isMemorization ? Icons.auto_stories_rounded : Icons.replay_rounded, color: r.isMemorization ? AppColors.success : AppColors.emerald),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(r.student, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${r.range} · ${r.date}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                            ]),
                          ),
                          Pill(r.evaluation, color: AppColors.goldDeep),
                        ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}
