/// Calendar dates are stored as TEXT 'YYYY-MM-DD' (months 'YYYY-MM'): they have no time zone,
/// sort correctly as strings, and make "this month" queries a simple range comparison.
abstract final class IsoDate {
  static String _p(int n, [int w = 2]) => n.toString().padLeft(w, '0');

  static String fromDateTime(DateTime d) => '${_p(d.year, 4)}-${_p(d.month)}-${_p(d.day)}';
  static String monthOf(DateTime d) => '${_p(d.year, 4)}-${_p(d.month)}';
  static String firstOfMonth(DateTime d) => fromDateTime(DateTime(d.year, d.month, 1));
  static String firstOfNextMonth(DateTime d) => fromDateTime(DateTime(d.year, d.month + 1, 1));

  static DateTime parse(String s) {
    final p = s.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }
}
