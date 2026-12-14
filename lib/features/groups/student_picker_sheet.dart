import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_body.dart';
import '../../data/models.dart';

/// Choose an active student (search by name / code / phone). [excludeIds] hides students already in a list.
Future<StudentRow?> showStudentPicker(BuildContext context, {Set<int> excludeIds = const {}, String title = 'اختيار طالبة'}) {
  return showModalBottomSheet<StudentRow>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => _StudentPicker(excludeIds: excludeIds, title: title),
  );
}

class _StudentPicker extends ConsumerStatefulWidget {
  const _StudentPicker({required this.excludeIds, required this.title});
  final Set<int> excludeIds;
  final String title;

  @override
  ConsumerState<_StudentPicker> createState() => _StudentPickerState();
}

class _StudentPickerState extends ConsumerState<_StudentPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final students = ref.watch(studentListProvider(StudentFilter(search: _query)));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: AppTheme.input(widget.title).copyWith(prefixIcon: const Icon(Icons.search_rounded), hintText: 'الاسم أو الرمز أو الهاتف'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: AsyncBody<List<StudentRow>>(
              value: students,
              builder: (all) {
                final list = all.where((s) => !widget.excludeIds.contains(s.id)).toList();
                if (list.isEmpty) return const EmptyState(icon: Icons.search_off_rounded, title: 'لا توجد نتائج');
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: const CircleAvatar(backgroundColor: AppColors.beige, child: Icon(Icons.person_rounded, color: AppColors.emerald)),
                    title: Text(list[i].fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${list[i].code}  ·  ${list[i].groupName ?? 'بدون فوج'}'),
                    onTap: () => Navigator.pop(context, list[i]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
