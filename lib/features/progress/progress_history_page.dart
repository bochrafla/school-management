import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';

/// Complete, never-overwritten history. A mistaken record is voided (greyed out), not erased.
class ProgressHistoryPage extends ConsumerStatefulWidget {
  const ProgressHistoryPage({super.key, required this.studentId});
  final int studentId;

  @override
  ConsumerState<ProgressHistoryPage> createState() => _ProgressHistoryPageState();
}

class _ProgressHistoryPageState extends ConsumerState<ProgressHistoryPage> {
  String _kind = 'all';

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(studentHistoryProvider(widget.studentId));
    return Scaffold(
      appBar: appBar('سجل الحفظ والمراجعة'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: ChoiceRow<String>(options: const [('all', 'الكل'), ('memorization', 'الحفظ'), ('revision', 'المراجعة')], value: _kind, onChanged: (v) => setState(() => _kind = v)),
        ),
        Expanded(
          child: AsyncBody<List<ProgressItem>>(
            value: history,
            builder: (all) {
              final list = all.where((h) => _kind == 'all' || (_kind == 'memorization') == h.isMemorization).toList();
              if (list.isEmpty) return const EmptyState(icon: Icons.menu_book_rounded, title: 'لا توجد تسجيلات');
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final h = list[i];
                  return Opacity(
                    opacity: h.voided ? 0.5 : 1,
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Icon(h.isMemorization ? Icons.auto_stories_rounded : Icons.replay_rounded, color: h.isMemorization ? AppColors.success : AppColors.emerald),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(h.range, style: TextStyle(fontWeight: FontWeight.w700, decoration: h.voided ? TextDecoration.lineThrough : null)),
                            Text('${h.date} · ${h.juzText} · ${h.ayahCount} آية', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                            if (h.comments != null) Text(h.comments!, style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 4),
                            Wrap(spacing: 6, children: [Pill(h.evaluation, color: AppColors.goldDeep), if (h.voided) const Pill('ملغاة', color: AppColors.danger)]),
                          ]),
                        ),
                        if (!h.voided)
                          IconButton(
                            tooltip: 'إلغاء هذا التسجيل',
                            icon: const Icon(Icons.undo_rounded, color: AppColors.danger),
                            onPressed: () async {
                              final reason = await askReason(context, title: 'إلغاء التسجيل', hint: 'سبب الإلغاء');
                              if (reason == null || !context.mounted) return;
                              await guarded(context, () => ref.read(progressRepositoryProvider).voidRecord(memorization: h.isMemorization, id: h.id, reason: reason));
                            },
                          ),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
