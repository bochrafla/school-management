import '../l10n/arabic_format.dart';

/// Helpers for "last N months" charts: gaps are filled with zero so bars line up with month labels.
abstract final class MonthSeries {
  /// ['2026-07', ..., '2026-12'] ending at [now]'s month.
  static List<String> lastKeys(int n, DateTime now) => [
        for (var i = n - 1; i >= 0; i--) _key(DateTime(now.year, now.month - i, 1)),
      ];

  static String _key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  /// '2026-12' -> 'ديسمبر'
  static String shortLabel(String key) => ArabicFormat.months[int.parse(key.substring(5, 7)) - 1];

  static List<double> align(List<String> keys, Map<String, num> values) => [for (final k in keys) (values[k] ?? 0).toDouble()];
}
