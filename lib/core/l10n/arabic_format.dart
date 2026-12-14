/// Arabic date/number formatting. Latin digits (0-9) are used, as is customary in Algeria.
abstract final class ArabicFormat {
  /// Index = DateTime.weekday - 1 (Monday first).
  static const List<String> weekdays = [
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];

  /// Gregorian month names as used in Algeria.
  static const List<String> months = [
    'جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان',
    'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  static String weekday(DateTime d) => weekdays[d.weekday - 1];

  /// "الجمعة 04 ديسمبر"
  static String dayAndMonth(DateTime d) =>
      '${weekday(d)} ${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]}';

  /// "الجمعة 04 ديسمبر 2026"
  static String fullDate(DateTime d) => '${dayAndMonth(d)} ${d.year}';

  /// '2026-12' -> 'ديسمبر 2026'
  static String periodLabel(String period) {
    final p = period.split('-');
    return '${months[int.parse(p[1]) - 1]} ${p[0]}';
  }

  /// 480 -> "08:00"
  static String minutes(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  /// "08:00 – 12:00"
  static String timeRange(int start, int end) => '${minutes(start)} – ${minutes(end)}';

  /// 12500 -> "12 500 دج"
  static String dzd(int amount) {
    final s = amount.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('\u00A0');
      b.write(s[i]);
    }
    return '${amount < 0 ? '-' : ''}$b دج';
  }
}
