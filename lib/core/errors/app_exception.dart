import '../l10n/strings.dart';

/// An error whose message is safe and meaningful to show to the teacher (Arabic).
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Turns low-level database errors (constraint / trigger messages) into clear Arabic messages.
/// Anything unknown becomes the generic message; the original error is never shown to the user.
String arabicMessageFor(Object error) {
  if (error is AppException) return error.message;
  final t = error.toString();
  const rules = <String, String>{
    'learning_groups.name': 'اسم الفوج مستخدم من قبل',
    'uq_learning_groups_name_active': 'اسم الفوج مستخدم من قبل',
    'sessions.group_id': 'هذه الحصة موجودة مسبقاً لهذا الفوج في نفس التاريخ والوقت',
    'payments.idempotency_key': 'تم تسجيل هذه الدفعة من قبل',
    'subscription_periods.student_id': 'اشتراك هذا الشهر موجود مسبقاً',
    'progress_levels.kind': 'هذا المستوى موجود مسبقاً',
    'payment exceeds': 'المبلغ يتجاوز المتبقي من اشتراك هذا الشهر',
    'attendance must be recorded': 'سجّلي حضور أو غياب جميع الطالبات قبل إنهاء الحصة',
    'history is preserved': 'لا يمكن حذف السجلات التاريخية. يمكن أرشفتها أو إلغاؤها فقط',
    'append-only': 'لا يمكن تعديل سجل الحفظ أو المراجعة. ألغيه وأضيفي سجلاً جديداً',
    'FOREIGN KEY': 'لا يمكن تنفيذ العملية لأن بيانات أخرى مرتبطة بها',
  };
  for (final e in rules.entries) {
    if (t.contains(e.key)) return e.value;
  }
  return S.genericError;
}
