import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_body.dart';
import '../../core/widgets/month_navigator.dart';
import '../../core/widgets/pill.dart';
import '../../core/widgets/stat_tile.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../data/models.dart';
import '../../domain/enums.dart';
import '../reports/export_sheet.dart';
import 'payment_sheet.dart';

/// Monthly subscriptions: who paid, who still owes, record payments, share receipts.
class PaymentsPage extends ConsumerStatefulWidget {
  const PaymentsPage({super.key});

  @override
  ConsumerState<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends ConsumerState<PaymentsPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  String _status = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _ensure();
  }

  /// Bills every active student for the month (only up to the current month; never the future).
  Future<void> _ensure() async {
    final now = DateTime.now();
    if (_month.isAfter(DateTime(now.year, now.month, 1))) return;
    try {
      await ref.read(paymentsRepositoryProvider).ensureMonth(_month);
    } catch (_) {/* shown as an empty list; retried on next change */}
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(paymentsSummaryProvider(_month));
    final rows = ref.watch(paymentsMonthProvider(PeriodQuery(_month, status: _status, search: _search)));
    final future = _month.isAfter(DateTime(DateTime.now().year, DateTime.now().month, 1));

    return Scaffold(
      appBar: appBar('المدفوعات', actions: [
        IconButton(
          tooltip: 'التقرير المالي',
          icon: const Icon(Icons.ios_share_rounded, color: AppColors.emerald),
          onPressed: () => showExportSheet(context, ref, () => ref.read(reportsRepositoryProvider).financialReport(_month)),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        MonthNavigator(month: _month, onChanged: (m) {
          setState(() => _month = m);
          _ensure();
        }),
        AsyncBody<MonthSummary>(
          value: summary,
          builder: (s) => Column(children: [
            StatGrid(children: [
              StatTile(icon: Icons.account_balance_wallet_rounded, value: ArabicFormat.dzd(s.expected), label: 'الدخل المتوقع', accent: AppColors.emerald),
              StatTile(icon: Icons.payments_rounded, value: ArabicFormat.dzd(s.collected), label: 'المحصّل', accent: AppColors.success),
              StatTile(icon: Icons.pending_actions_rounded, value: ArabicFormat.dzd(s.outstanding), label: 'المتبقي', accent: AppColors.warning),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              Pill('مدفوع ${s.paidCount}', color: AppColors.success),
              Pill('جزئي ${s.partialCount}', color: AppColors.warning),
              Pill('غير مدفوع ${s.unpaidCount}', color: AppColors.danger),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            hintText: 'بحث بالاسم أو الرمز',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: AppColors.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.beige)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.beige)),
          ),
          onChanged: (v) => setState(() => _search = v),
        ),
        const SizedBox(height: 8),
        ChoiceRow<String>(
          options: [('all', 'الكل'), (PaymentStatus.unpaid.name, 'غير مدفوع'), (PaymentStatus.partial.name, 'جزئي'), (PaymentStatus.paid.name, 'مدفوع')],
          value: _status,
          onChanged: (v) => setState(() => _status = v),
        ),
        const SizedBox(height: 12),
        if (future)
          const AppCard(child: Text('لا تُنشأ اشتراكات للأشهر القادمة. ارجعي إلى الشهر الحالي أو السابق.', style: AppText.statLabel))
        else
          AsyncBody<List<PeriodRow>>(
            value: rows,
            builder: (list) => list.isEmpty
                ? const AppCard(child: Text('لا توجد اشتراكات مطابقة. تُنشأ اشتراكات الشهر تلقائياً للطالبات النشطات.', style: AppText.statLabel))
                : Column(children: [for (final p in list) Padding(padding: const EdgeInsets.only(bottom: 8), child: _PeriodTile(period: p))]),
          ),
      ]),
    );
  }
}

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.period});
  final PeriodRow period;

  Color get _color => switch (period.status) {
        PaymentStatus.paid => AppColors.success,
        PaymentStatus.partial => AppColors.warning,
        PaymentStatus.unpaid => AppColors.danger,
      };

  @override
  Widget build(BuildContext context) {
    final p = period;
    return AppCard(
      onTap: () => showPaymentSheet(context, p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.fullName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('${p.code} · ${p.category.label}', style: AppText.statLabel),
            ]),
          ),
          Pill(p.status.label, color: _color, filled: true),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: p.amountDue == 0 ? 1 : (p.paid / p.amountDue).clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: AppColors.beige, color: _color),
        ),
        const SizedBox(height: 6),
        Text('${ArabicFormat.dzd(p.paid)} من ${ArabicFormat.dzd(p.amountDue)}', style: AppText.statLabel),
      ]),
    );
  }
}
