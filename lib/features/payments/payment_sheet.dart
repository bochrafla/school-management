import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors/app_exception.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/digits.dart';
import '../../core/utils/iso_date.dart';
import '../../core/widgets/date_field.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../data/repositories/payments_repository.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../domain/validators.dart';
import '../students/student_detail_page.dart';

/// Records a (partial or full) payment for one student-month. Only a teacher can confirm it.
Future<void> showPaymentSheet(BuildContext context, PeriodRow period) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => _PaymentSheet(period: period),
  );
}

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({required this.period});
  final PeriodRow period;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  final String _key = PaymentsRepository.newIdempotencyKey(); // one key per sheet: a double tap cannot pay twice
  PeriodDetail? _detail;
  PaymentMethod _method = PaymentMethod.cash;
  String _date = IsoDate.fromDateTime(DateTime.now());
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final d = await ref.read(paymentsRepositoryProvider).period(widget.period.periodId);
      if (!mounted) return;
      setState(() {
        _detail = d;
        if (d != null && d.remaining > 0) _amount.text = '${d.remaining}';
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final d = _detail!;
    final teacher = ref.read(currentTeacherProvider);
    if (teacher == null) return;
    final amount = int.tryParse(Digits.toLatin(_amount.text.trim()));
    final error = Validators.paymentAmount(amount, remaining: d.remaining);
    setState(() => _error = error);
    if (error != null) return;

    setState(() => _saving = true);
    try {
      final id = await ref.read(paymentsRepositoryProvider).recordPayment(
            periodId: d.id,
            amount: amount!,
            paidOn: IsoDate.parse(_date),
            method: _method,
            role: teacher.role,
            teacherId: teacher.id,
            idempotencyKey: _key,
            notes: _notes.text,
          );
      final receipt = await ref.read(paymentsRepositoryProvider).receipt(id);
      if (!mounted) return;
      Navigator.pop(context);
      if (receipt != null) await _showDone(receipt);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, arabicMessageFor(e), error: true);
      }
    }
  }

  Future<void> _showDone(ReceiptData r) async {
    final nav = Navigator.of(context, rootNavigator: true);
    await showDialog<void>(
      context: nav.context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 44),
        title: const Text('تم تسجيل الدفعة'),
        content: Text('رقم الوصل: ${r.receiptNo}\nالمبلغ: ${ArabicFormat.dzd(r.amount)}\n${r.remaining > 0 ? 'المتبقي: ${ArabicFormat.dzd(r.remaining)}' : 'الاشتراك مدفوع بالكامل'}', style: const TextStyle(height: 1.8)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(150, 44)),
            icon: const Icon(Icons.share_rounded),
            label: const Text('مشاركة الوصل'),
            onPressed: () async {
              await guarded(ctx, () => ref.read(exportServiceProvider).shareReceipt(r));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.period;
    final d = _detail;
    final teacher = ref.watch(currentTeacherProvider);
    final allowed = teacher != null && Permissions.can(teacher.role, Permission.confirmPayment);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: d == null
          ? const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
          : SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(p.fullName, style: AppText.pageTitle),
                Text('${p.code} · ${ArabicFormat.periodLabel(d.period)}', style: AppText.statLabel),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _Fig('المستحق', ArabicFormat.dzd(d.amountDue), AppColors.emerald)),
                  Expanded(child: _Fig('المدفوع', ArabicFormat.dzd(d.paid), AppColors.success)),
                  Expanded(child: _Fig('المتبقي', ArabicFormat.dzd(d.remaining), d.remaining > 0 ? AppColors.warning : AppColors.success)),
                ]),
                const SizedBox(height: 6),
                Text('يغطي الاشتراك ${d.sessionsCovered} حصص', style: AppText.statLabel),
                if (d.remaining <= 0)
                  const Padding(padding: EdgeInsets.only(top: 12), child: Pill('هذا الشهر مدفوع بالكامل', color: AppColors.success, icon: Icons.check_circle_rounded))
                else ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]'))],
                    decoration: AppTheme.input('المبلغ (دج)').copyWith(errorText: _error),
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    ActionChip(label: const Text('المبلغ كاملاً'), onPressed: () => setState(() => _amount.text = '${d.remaining}')),
                    if (d.remaining > 1) ActionChip(label: const Text('النصف'), onPressed: () => setState(() => _amount.text = '${d.remaining ~/ 2}')),
                  ]),
                  const SizedBox(height: 12),
                  ChoiceRow<PaymentMethod>(options: [for (final m in PaymentMethod.values) (m, m.label)], value: _method, onChanged: (m) => setState(() => _method = m)),
                  const SizedBox(height: 12),
                  DateField(label: 'تاريخ الدفع', value: _date, lastDate: DateTime.now(), onChanged: (v) => setState(() => _date = v ?? _date)),
                  const SizedBox(height: 12),
                  TextField(controller: _notes, decoration: AppTheme.input('ملاحظات (اختياري)')),
                  const SizedBox(height: 14),
                  if (!allowed) const Padding(padding: EdgeInsets.only(bottom: 8), child: Pill('تأكيد الدفع من صلاحيات المعلمة فقط', color: AppColors.danger, icon: Icons.lock_rounded)),
                  FilledButton(
                    onPressed: (_saving || !allowed) ? null : _confirm,
                    child: _saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('تأكيد استلام الدفعة'),
                  ),
                ],
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentDetailPage(studentId: p.studentId)));
                  },
                  child: const Text('عرض ملف الطالبة وسجل مدفوعاتها'),
                ),
              ]),
            ),
    );
  }
}

class _Fig extends StatelessWidget {
  const _Fig(this.label, this.value, this.color);
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: AppText.statLabel),
      ]);
}
