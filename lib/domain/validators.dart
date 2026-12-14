import '../core/l10n/strings.dart';
import '../core/utils/digits.dart';
import 'enums.dart';

/// Input validation, pure Dart (unit-tested without Flutter). Each returns an Arabic message or null.
abstract final class Validators {
  static String normalizePhone(String v) => Digits.toLatin(v).replaceAll(RegExp(r'[\s\-.()]'), '');

  static String? requiredText(String? v) => (v == null || v.trim().isEmpty) ? S.required : null;

  /// Algerian mobiles (05/06/07 + 8 digits, or +213...) and landlines are accepted; we only insist
  /// on a plausible digit string, because the teacher may also record a relative's number.
  static String? phone(String? v, {bool required = false}) {
    final p = normalizePhone(v ?? '');
    if (p.isEmpty) return required ? S.required : null;
    return RegExp(r'^\+?[0-9]{8,15}$').hasMatch(p) ? null : 'رقم الهاتف غير صالح';
  }

  /// `iso` is 'YYYY-MM-DD'. Children need a birth date and must be under 18; women's is optional.
  static String? birthDate(String? iso, StudentCategory category, DateTime today) {
    if (iso == null || iso.isEmpty) return category == StudentCategory.child ? 'تاريخ الميلاد مطلوب للأطفال' : null;
    final d = tryParseIso(iso);
    if (d == null) return 'تاريخ غير صالح';
    if (d.isAfter(today)) return 'تاريخ الميلاد لا يمكن أن يكون في المستقبل';
    final age = ageOn(d, today);
    if (age > 100) return 'تاريخ الميلاد غير منطقي';
    if (category == StudentCategory.child && age >= 18) return 'عمرها 18 سنة أو أكثر: صنّفيها ضمن النساء';
    return null;
  }

  static DateTime? tryParseIso(String s) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (m == null) return null;
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    final dt = DateTime(y, mo, d);
    return (dt.year == y && dt.month == mo && dt.day == d) ? dt : null; // rejects 2026-02-31
  }

  static int ageOn(DateTime birth, DateTime on) {
    var age = on.year - birth.year;
    if (on.month < birth.month || (on.month == birth.month && on.day < birth.day)) age--;
    return age;
  }

  static String? ayahRange({required int surahAyahCount, required int? start, required int? end}) {
    if (start == null || end == null) return 'حدّدي الآية الأولى والأخيرة';
    if (start < 1 || end < 1) return 'رقم الآية يبدأ من 1';
    if (start > surahAyahCount || end > surahAyahCount) return 'السورة فيها $surahAyahCount آية فقط';
    if (end < start) return 'الآية الأخيرة قبل الآية الأولى';
    return null;
  }

  static String? timeRange(int start, int end) => end > start ? null : 'وقت النهاية يجب أن يكون بعد وقت البداية';

  /// Whole dinars only; no decimals, no zero, not above what is still owed.
  static String? paymentAmount(int? amount, {required int remaining}) {
    if (amount == null || amount <= 0) return 'أدخلي مبلغاً صحيحاً أكبر من صفر';
    if (amount > remaining) return 'المبلغ أكبر من المتبقي ($remaining دج)';
    return null;
  }
}

/// Everything the student form collects.
class StudentInput {
  const StudentInput({
    required this.firstName,
    required this.lastName,
    required this.category,
    required this.registrationDate,
    this.dateOfBirth,
    this.phone,
    this.motherPhone,
    this.address,
    this.notes,
    this.groupId,
    this.memorizationLevelId,
    this.revisionLevelId,
    this.initialSurahId,
    this.initialAyah,
  });

  final String firstName, lastName, registrationDate;
  final StudentCategory category;
  final String? dateOfBirth, phone, motherPhone, address, notes;
  final int? groupId, memorizationLevelId, revisionLevelId, initialSurahId, initialAyah;

  /// field name -> message. Empty map = valid.
  Map<String, String> validate(DateTime today) {
    final e = <String, String>{};
    void add(String f, String? m) {
      if (m != null) e[f] = m;
    }

    add('firstName', Validators.requiredText(firstName));
    add('lastName', Validators.requiredText(lastName));
    add('birthDate', Validators.birthDate(dateOfBirth, category, today));
    add('phone', Validators.phone(phone));
    add('motherPhone', Validators.phone(motherPhone, required: category == StudentCategory.child));
    final reg = Validators.tryParseIso(registrationDate);
    if (reg == null) {
      e['registrationDate'] = 'تاريخ التسجيل غير صالح';
    } else if (reg.isAfter(today)) {
      e['registrationDate'] = 'تاريخ التسجيل لا يمكن أن يكون في المستقبل';
    }
    if ((initialSurahId == null) != (initialAyah == null)) e['initialPosition'] = 'اختاري السورة والآية معاً';
    return e;
  }
}
