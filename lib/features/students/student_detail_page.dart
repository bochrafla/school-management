import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../../domain/validators.dart';
import '../attendance/student_attendance_card.dart';
import '../payments/student_payments_card.dart';
import '../progress/student_progress_card.dart';
import '../reports/export_sheet.dart';
import 'student_form_page.dart';

/// Everything about one student: personal data, Quran progress + charts, attendance, payments, history.
class StudentDetailPage extends ConsumerWidget {
  const StudentDetailPage({super.key, required this.studentId});
  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(studentDetailProvider(studentId));
    return AsyncBody<StudentDetail?>(
      value: detail,
      builder: (s) {
        if (s == null) return Scaffold(appBar: appBar('الطالبة'), body: const EmptyState(icon: Icons.person_off_rounded, title: 'الطالبة غير موجودة'));
        return Scaffold(
          appBar: appBar(s.fullName, actions: [
            PopupMenuButton<String>(
              tooltip: 'المزيد',
              onSelected: (v) => _onMenu(context, ref, s, v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
                const PopupMenuItem(value: 'report', child: Text('تقرير الطالبة (PDF / Excel)')),
                const PopupMenuItem(value: 'quran', child: Text('تقرير الحفظ (PDF / Excel)')),
                PopupMenuItem(value: 'archive', child: Text(s.status == StudentStatus.active ? 'أرشفة الطالبة' : 'استعادة الطالبة')),
              ],
            ),
          ]),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            _Header(s),
            const SectionTitle('البيانات'),
            _Info(s),
            const SectionTitle('الحفظ والمراجعة'),
            StudentProgressCard(student: s),
            const SectionTitle('الحضور والغياب'),
            StudentAttendanceCard(studentId: s.id),
            const SectionTitle('المدفوعات'),
            StudentPaymentsCard(studentId: s.id),
            const SectionTitle('سجل الأفواج'),
            _GroupHistory(studentId: s.id),
          ]),
        );
      },
    );
  }

  Future<void> _onMenu(BuildContext context, WidgetRef ref, StudentDetail s, String action) async {
    switch (action) {
      case 'edit':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentFormPage(studentId: s.id)));
      case 'report':
        await showExportSheet(context, ref, () => ref.read(reportsRepositoryProvider).studentReport(s.id));
      case 'quran':
        await showExportSheet(context, ref, () => ref.read(reportsRepositoryProvider).quranProgressReport(s.id));
      case 'archive':
        final archiving = s.status == StudentStatus.active;
        final ok = await confirm(
          context,
          title: archiving ? 'أرشفة الطالبة' : 'استعادة الطالبة',
          message: archiving
              ? 'ستخرج ${s.fullName} من فوجها ولن تظهر في الحصص الجديدة. تبقى كل سجلات الحضور والحفظ والمدفوعات محفوظة.'
              : 'ستعود ${s.fullName} إلى قائمة الطالبات النشطات. يمكنك إسناد فوج لها من تعديل البيانات.',
          confirmLabel: archiving ? 'أرشفة' : 'استعادة',
          destructive: archiving,
        );
        if (!ok || !context.mounted) return;
        final repo = ref.read(studentsRepositoryProvider);
        await guarded(context, () => archiving ? repo.archive(s.id) : repo.restore(s.id));
    }
  }
}

class _Header extends StatelessWidget {
  const _Header(this.s);
  final StudentDetail s;

  @override
  Widget build(BuildContext context) {
    final isWoman = s.category == StudentCategory.woman;
    return AppCard(
      child: Row(children: [
        CircleAvatar(
          radius: 32,
          backgroundColor: isWoman ? AppColors.emerald : AppColors.gold,
          child: Text(String.fromCharCode(s.firstName.runes.first),
              style: TextStyle(fontSize: 28, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, color: isWoman ? AppColors.ivory : AppColors.deepGreen)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.fullName, style: AppText.pageTitle.copyWith(fontSize: 22)),
            Text(s.code, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              Pill(s.category.label, color: isWoman ? AppColors.emerald : AppColors.goldDeep),
              Pill(s.status.label, color: s.status == StudentStatus.active ? AppColors.success : AppColors.muted),
              Pill(s.groupName ?? 'بدون فوج', color: AppColors.emerald, icon: Icons.diversity_3_rounded),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.s);
  final StudentDetail s;

  @override
  Widget build(BuildContext context) {
    final dob = s.dateOfBirth == null ? null : Validators.tryParseIso(s.dateOfBirth!);
    final age = dob == null ? null : Validators.ageOn(dob, DateTime.now());
    Widget row(String label, String? value, {bool ltr = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: Text(label, style: AppText.statLabel)),
            Expanded(
              child: Directionality(
                textDirection: ltr ? TextDirection.ltr : Directionality.of(context),
                child: Align(alignment: AlignmentDirectional.centerStart, child: SelectableText(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w600))),
              ),
            ),
          ]),
        );
    return AppCard(
      child: Column(children: [
        row('تاريخ الميلاد', dob == null ? null : '${ArabicFormat.fullDate(dob)}  ($age سنة)'),
        row('تاريخ التسجيل', ArabicFormat.fullDate(IsoDate.parse(s.registrationDate))),
        row('الهاتف', s.phone, ltr: true),
        if (s.category == StudentCategory.child) row('هاتف الأم', s.motherPhone, ltr: true),
        row('العنوان', s.address),
        row('ملاحظات', s.notes),
      ]),
    );
  }
}

class _GroupHistory extends ConsumerWidget {
  const _GroupHistory({required this.studentId});
  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(studentMembershipsProvider(studentId));
    return AppCard(
      child: AsyncBody<List<MembershipRow>>(
        value: history,
        builder: (rows) => rows.isEmpty
            ? const Text('لم تُسند إلى أي فوج بعد', style: AppText.statLabel)
            : Column(children: [
                for (final m in rows)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(m.leftOn == null ? Icons.radio_button_checked_rounded : Icons.history_rounded, color: m.leftOn == null ? AppColors.success : AppColors.muted),
                    title: Text(m.groupName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(m.leftOn == null ? 'منذ ${m.joinedOn}' : '${m.joinedOn}  ←  ${m.leftOn}'),
                  ),
              ]),
      ),
    );
  }
}
