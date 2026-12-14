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
import 'group_detail_page.dart';

class GroupsPage extends ConsumerWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider);
    return Scaffold(
      appBar: appBar('الأفواج'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showGroupEditor(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('فوج جديد'),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.ivory,
      ),
      body: AsyncBody<List<GroupRow>>(
        value: groups,
        builder: (list) => list.isEmpty
            ? const EmptyState(icon: Icons.diversity_3_rounded, title: 'لا توجد أفواج بعد', subtitle: 'أنشئي فوجاً ثم أضيفي إليه الطالبات وحدّدي مواعيد حصصه')
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => AppCard(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GroupDetailPage(groupId: list[i].id))),
                  child: Row(children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(color: AppColors.beige, shape: BoxShape.circle),
                      child: const Icon(Icons.diversity_3_rounded, color: AppColors.emerald),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(list[i].name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        if (list[i].description != null) Text(list[i].description!, style: AppText.statLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    Pill('${list[i].memberCount} طالبة', color: AppColors.emerald),
                    const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
                  ]),
                ),
              ),
      ),
    );
  }
}

/// Create (group == null) or rename a group. Returns the new group's id when created.
Future<int?> showGroupEditor(BuildContext context, WidgetRef ref, {GroupRow? group}) async {
  final name = TextEditingController(text: group?.name);
  final description = TextEditingController(text: group?.description);
  final repo = ref.read(groupsRepositoryProvider);
  final result = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(group == null ? 'فوج جديد' : 'تعديل الفوج'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, autofocus: true, decoration: AppTheme.input('اسم الفوج *')),
        const SizedBox(height: 12),
        TextField(controller: description, decoration: AppTheme.input('وصف (اختياري)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () async {
            final id = await guarded<int>(ctx, () async {
              if (group == null) return repo.create(name.text, description.text);
              await repo.update(group.id, name.text, description.text);
              return group.id;
            });
            if (id != null && ctx.mounted) Navigator.pop(ctx, id);
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
  name.dispose();
  description.dispose();
  return result;
}
