import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';

/// Customise the memorization / revision levels. Levels are deactivated, never deleted,
/// so old records keep their evaluation.
class LevelsPage extends ConsumerStatefulWidget {
  const LevelsPage({super.key});

  @override
  ConsumerState<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends ConsumerState<LevelsPage> {
  LevelKind _kind = LevelKind.memorization;

  Future<void> _edit({LevelItem? level}) async {
    final c = TextEditingController(text: level?.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(level == null ? 'مستوى جديد' : 'تعديل اسم المستوى'),
        content: TextField(controller: c, autofocus: true, decoration: AppTheme.input('اسم المستوى')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(96, 44)), onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    c.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final repo = ref.read(progressRepositoryProvider);
    await guarded(context, () => level == null ? repo.addLevel(_kind, name) : repo.renameLevel(level.id, name));
  }

  @override
  Widget build(BuildContext context) {
    final levels = ref.watch(levelsProvider(_kind));
    return Scaffold(
      appBar: appBar('مستويات الحفظ والمراجعة'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('مستوى جديد'),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.ivory,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 96), children: [
        SegmentedButton<LevelKind>(
          segments: const [ButtonSegment(value: LevelKind.memorization, label: Text('الحفظ')), ButtonSegment(value: LevelKind.revision, label: Text('المراجعة'))],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 8),
        const Text('تُستعمل هذه المستويات في ملف الطالبة وفي تقييم كل تسجيل. المستوى المعطَّل لا يظهر في الاختيار لكن يبقى في السجلات القديمة.', style: AppText.statLabel),
        const SizedBox(height: 12),
        AsyncBody<List<LevelItem>>(
          value: levels,
          builder: (list) => Column(children: [
            for (final l in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text(l.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: l.isActive ? AppColors.ink : AppColors.muted, decoration: l.isActive ? null : TextDecoration.lineThrough))),
                    if (l.isDefault) const Pill('افتراضي', color: AppColors.muted),
                    IconButton(tooltip: 'تعديل الاسم', icon: const Icon(Icons.edit_rounded, color: AppColors.emerald), onPressed: () => _edit(level: l)),
                    Switch(value: l.isActive, onChanged: (v) => guarded(context, () => ref.read(progressRepositoryProvider).setLevelActive(l.id, v))),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
