import 'dart:math';

import '../../core/errors/app_exception.dart';
import '../../core/utils/iso_date.dart';
import '../../domain/enums.dart';
import '../../domain/permissions.dart';
import '../../domain/validators.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';
import 'settings_repository.dart';

/// Monthly subscriptions (500 DZD = 4 sessions by default). Payment status comes ONLY from payments
/// (DB triggers); attendance can never change it.
class PaymentsRepository {
  PaymentsRepository(this._db, this._settings);
  final Db _db;
  final SettingsRepository _settings;

  /// Creates the month's bill for every active student who is registered by then (idempotent).
  Future<void> ensureMonth(DateTime month) async {
    final fee = await _settings.getInt('subscription_fee_dzd', fallback: 500);
    final sessions = await _settings.getInt('sessions_per_subscription', fallback: 4);
    await _db.run(Q.periodsEnsure, [IsoDate.monthOf(month), fee, sessions]);
  }

  Stream<List<PeriodRow>> watchMonth(DateTime month, {String status = 'all', String search = ''}) => _db
      .watch(Q.paymentsMonthList, [IsoDate.monthOf(month), status, search.trim()])
      .map((rs) => rs.map(PeriodRow.fromRow).toList());

  Stream<MonthSummary> watchSummary(DateTime month) =>
      _db.watch(Q.paymentsMonthSummary, [IsoDate.monthOf(month)]).map((rs) => MonthSummary.fromRow(rs.first));

  Future<MonthSummary> summary(DateTime month) async =>
      MonthSummary.fromRow((await _db.rows(Q.paymentsMonthSummary, [IsoDate.monthOf(month)])).first);

  Future<List<PeriodRow>> monthRows(DateTime month, {String status = 'all'}) async =>
      (await _db.rows(Q.paymentsMonthList, [IsoDate.monthOf(month), status, ''])).map(PeriodRow.fromRow).toList();

  Future<PeriodDetail?> period(int id) async {
    final rs = await _db.rows(Q.periodById, [id]);
    return rs.isEmpty ? null : PeriodDetail.fromRow(rs.first);
  }

  /// Fresh key per payment sheet: pressing "confirm" twice cannot create two payments.
  static String newIdempotencyKey() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  /// Records money received. Only a teacher may confirm a payment. Returns the payment id.
  Future<int> recordPayment({
    required int periodId,
    required int amount,
    required DateTime paidOn,
    required PaymentMethod method,
    required UserRole role,
    required int teacherId,
    required String idempotencyKey,
    String? notes,
  }) async {
    if (!Permissions.can(role, Permission.confirmPayment)) {
      throw const AppException('تأكيد الدفع من صلاحيات المعلمة فقط');
    }
    final p = await period(periodId);
    if (p == null) throw const AppException('اشتراك هذا الشهر غير موجود');
    final error = Validators.paymentAmount(amount, remaining: p.remaining);
    if (error != null) throw AppException(error);

    try {
      return await _db.tx(() async {
        await _db.run(Q.receiptCounterBump);
        final n = ((await _db.rows(Q.receiptCounterGet)).first['n'] as num).toInt();
        final receipt = '${paidOn.year}-${n.toString().padLeft(6, '0')}';
        final completes = p.paid + amount >= p.amountDue;
        final covered = completes ? p.sessionsCovered - p.coveredSoFar : amount * p.sessionsCovered ~/ p.amountDue;
        return _db.insert(Q.paymentInsert, [
          periodId, p.studentId, p.period, amount, IsoDate.fromDateTime(paidOn),
          completes ? PaymentStatus.paid.name : PaymentStatus.partial.name, method.name,
          covered < 0 ? 0 : covered, receipt, idempotencyKey, teacherId,
          (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
        ]);
      });
    } catch (e) {
      throw AppException(arabicMessageFor(e));
    }
  }

  /// A wrong payment is voided (kept in history), never deleted; the month's balance re-opens automatically.
  Future<void> voidPayment({required int paymentId, required UserRole role, String? reason}) async {
    if (!Permissions.can(role, Permission.voidPayment)) throw const AppException('إلغاء الدفع من صلاحيات المعلمة فقط');
    await _db.run(Q.paymentVoid, [paymentId, (reason == null || reason.trim().isEmpty) ? 'تصحيح إدخال' : reason.trim()]);
  }

  Stream<List<PaymentRecord>> watchStudentPayments(int studentId) =>
      _db.watch(Q.studentPayments, [studentId]).map((rs) => rs.map(PaymentRecord.fromRow).toList());

  Stream<List<PeriodSummary>> watchStudentPeriods(int studentId) =>
      _db.watch(Q.studentPeriods, [studentId]).map((rs) => rs.map(PeriodSummary.fromRow).toList());

  Future<List<PaymentRecord>> studentPayments(int studentId) async =>
      (await _db.rows(Q.studentPayments, [studentId])).map(PaymentRecord.fromRow).toList();

  Future<List<PeriodSummary>> studentPeriods(int studentId) async =>
      (await _db.rows(Q.studentPeriods, [studentId])).map(PeriodSummary.fromRow).toList();

  Future<ReceiptData?> receipt(int paymentId) async {
    final rs = await _db.rows(Q.paymentReceipt, [paymentId]);
    return rs.isEmpty ? null : ReceiptData.fromRow(rs.first);
  }

  Future<List<DbRow>> paymentsInMonth(DateTime month) =>
      _db.rows(Q.paymentsInMonth, [IsoDate.firstOfMonth(month), IsoDate.firstOfNextMonth(month)]);

  Stream<List<MonthValue>> watchIncomeTrend({int months = 6}) {
    final now = DateTime.now();
    final from = IsoDate.fromDateTime(DateTime(now.year, now.month - (months - 1), 1));
    return _db.watch(Q.incomeTrend, [from]).map((rs) => rs.map((r) => MonthValue.fromRow(r, valueKey: 'total')).toList());
  }
}
