import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';

/// Month-by-month status and the complete payment history (voided payments stay visible, struck through).
class StudentPaymentsCard extends ConsumerWidget {
  const StudentPaymentsCard({super.key, required this.studentId});
  final int studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periods = ref.watch(studentPeriodsProvider(studentId));
    final payments = ref.watch(studentPaymentsProvider(studentId));
    final teacher = ref.watch(currentTeacherProvider);
    final canVoid = teacher != null && Permissions.can(teacher.role, Permission.voidPayment);

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('الأشهر', style: AppText.sectionTitle),
        const SizedBox(height: 6),
        AsyncBody<List<PeriodSummary>>(
          value: periods,
          builder: (list) => list.isEmpty
              ? const Text('لم تُنشأ اشتراكات بعد (تُنشأ من قسم المدفوعات)', style: AppText.statLabel)
              : Column(children: [
                  for (final p in list.take(6))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(ArabicFormat.periodLabel(p.period), style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${ArabicFormat.dzd(p.paid)} من ${ArabicFormat.dzd(p.amountDue)}'),
                      trailing: Pill(p.status.label, color: switch (p.status) { PaymentStatus.paid => AppColors.success, PaymentStatus.partial => AppColors.warning, PaymentStatus.unpaid => AppColors.danger }),
                    ),
                ]),
        ),
        const Divider(height: 24),
        const Text('سجل الدفعات', style: AppText.sectionTitle),
        AsyncBody<List<PaymentRecord>>(
          value: payments,
          builder: (list) => list.isEmpty
              ? const Padding(padding: EdgeInsets.only(top: 6), child: Text('لا توجد دفعات', style: AppText.statLabel))
              : Column(children: [
                  for (final p in list)
                    Opacity(
                      opacity: p.voided ? 0.5 : 1,
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${ArabicFormat.dzd(p.amount)} · ${ArabicFormat.periodLabel(p.period)}', style: TextStyle(fontWeight: FontWeight.w700, decoration: p.voided ? TextDecoration.lineThrough : null)),
                        subtitle: Text('${p.paidOn} · ${p.method.label} · وصل ${p.receiptNo}${p.voided ? '\nملغاة: ${p.voidReason ?? ''}' : ''}'),
                        trailing: p.voided
                            ? null
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                  tooltip: 'مشاركة الوصل',
                                  icon: const Icon(Icons.receipt_long_rounded, color: AppColors.emerald),
                                  onPressed: () async {
                                    final r = await ref.read(paymentsRepositoryProvider).receipt(p.id);
                                    if (r != null && context.mounted) await guarded(context, () => ref.read(exportServiceProvider).shareReceipt(r));
                                  },
                                ),
                                if (canVoid)
                                  IconButton(
                                    tooltip: 'إلغاء الدفعة',
                                    icon: const Icon(Icons.undo_rounded, color: AppColors.danger),
                                    onPressed: () async {
                                      final reason = await askReason(context, title: 'إلغاء الدفعة', hint: 'سبب الإلغاء');
                                      if (reason == null || !context.mounted) return;
                                      await guarded(context, () => ref.read(paymentsRepositoryProvider).voidPayment(paymentId: p.id, role: teacher.role, reason: reason));
                                    },
                                  ),
                              ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }
}
