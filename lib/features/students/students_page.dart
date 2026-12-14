import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/select_field.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import 'student_detail_page.dart';
import 'student_form_page.dart';

class StudentsPage extends ConsumerStatefulWidget {
  const StudentsPage({super.key});

  @override
  ConsumerState<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends ConsumerState<StudentsPage> {
  StudentFilter _filter = const StudentFilter();

  @override
  Widget build(BuildContext context) {
    final students = ref.watch(studentListProvider(_filter));
    final groups = ref.watch(groupsProvider).value ?? const <GroupRow>[];

    return Scaffold(
      appBar: appBar('الطالبات'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StudentFormPage())),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('إضافة طالبة'),
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.ivory,
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Column(children: [
            TextField(
              decoration: InputDecoration(
                hintText: 'بحث بالاسم أو الرمز أو الهاتف',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.beige)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.beige)),
              ),
              onChanged: (v) => setState(() => _filter = _filter.copyWith(search: v)),
            ),
            const SizedBox(height: 10),
            ChoiceRow<StudentCategory?>(
              options: const [(null, 'الكل'), (StudentCategory.child, 'الأطفال'), (StudentCategory.woman, 'النساء')],
              value: _filter.category,
              onChanged: (v) => setState(() => _filter = _filter.copyWith(category: v)),
            ),
            const SizedBox(height: 8),
            ChoiceRow<String>(
              options: const [('active', 'النشطات'), ('inactive', 'المؤرشفات'), ('all', 'الكل')],
              value: _filter.status,
              onChanged: (v) => setState(() => _filter = _filter.copyWith(status: v)),
            ),
            if (groups.isNotEmpty) ...[
              const SizedBox(height: 10),
              SelectField<int>(
                label: 'الفوج',
                value: _filter.groupId,
                allowClear: true,
                clearLabel: 'كل الأفواج',
                options: [for (final g in groups) SelectOption(g.id, g.name)],
                onChanged: (v) => setState(() => _filter = _filter.copyWith(groupId: v)),
              ),
            ],
          ]),
        ),
        Expanded(
          child: AsyncBody<List<StudentRow>>(
            value: students,
            builder: (list) => list.isEmpty
                ? EmptyState(
                    icon: Icons.groups_rounded,
                    title: 'لا توجد طالبات',
                    subtitle: _filter.search.isNotEmpty || _filter.category != null || _filter.groupId != null
                        ? 'جرّبي تغيير البحث أو التصفية'
                        : 'ابدئي بإضافة أول طالبة بالزر أدناه',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => StudentTile(student: list[i]),
                  ),
          ),
        ),
      ]),
    );
  }
}

class StudentTile extends StatelessWidget {
  const StudentTile({super.key, required this.student, this.onTap});
  final StudentRow student;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = student;
    return AppCard(
      onTap: onTap ?? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentDetailPage(studentId: s.id))),
      child: Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: s.category == StudentCategory.woman ? AppColors.emerald : AppColors.gold,
          child: Text(s.firstName.isEmpty ? '؟' : String.fromCharCode(s.firstName.runes.first),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: s.category == StudentCategory.woman ? AppColors.ivory : AppColors.deepGreen)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('${s.code}  ·  ${s.groupName ?? 'بدون فوج'}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              Pill(s.category.label, color: s.category == StudentCategory.woman ? AppColors.emerald : AppColors.goldDeep),
              if (s.status == StudentStatus.inactive) const Pill('مؤرشفة', color: AppColors.muted),
              if (s.memorizationLevel != null) Pill('حفظ: ${s.memorizationLevel}', color: AppColors.success),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
      ]),
    );
  }
}
