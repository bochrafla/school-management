/// Calendar helpers for the day / week / month views. Week start is configurable (Saturday in Algeria).
abstract final class CalendarMath {
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// First day of the week containing [d]; [weekStart] uses DateTime.weekday (Saturday = 6).
  static DateTime weekStart(DateTime d, {int weekStart = DateTime.saturday}) {
    final delta = (d.weekday - weekStart + 7) % 7;
    return DateTime(d.year, d.month, d.day - delta);
  }

  static List<DateTime> weekDays(DateTime d, {int weekStart = DateTime.saturday}) {
    final s = CalendarMath.weekStart(d, weekStart: weekStart);
    return [for (var i = 0; i < 7; i++) DateTime(s.year, s.month, s.day + i)];
  }

  /// Rows of 7 cells for a month grid; days outside the month are null.
  static List<List<DateTime?>> monthGrid(DateTime month, {int weekStart = DateTime.saturday}) {
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = (first.weekday - weekStart + 7) % 7;
    final cells = <DateTime?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= daysInMonth; d++) DateTime(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
  }

  static DateTime addMonths(DateTime d, int n) => DateTime(d.year, d.month + n, 1);
}
