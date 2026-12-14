/// Expands weekly recurring rules into concrete sessions. Pure Dart: tested without a database.
class ScheduleRule {
  const ScheduleRule({
    required this.id,
    required this.groupId,
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
    required this.validFrom,
    this.validTo,
  });

  final int id, groupId;

  /// DateTime.weekday: Monday = 1 ... Sunday = 7.
  final int weekday;
  final int startMinutes, endMinutes;
  final String validFrom; // 'YYYY-MM-DD'
  final String? validTo;
}

class PlannedSession {
  const PlannedSession(this.groupId, this.scheduleId, this.date, this.startMinutes, this.endMinutes);
  final int groupId, scheduleId, startMinutes, endMinutes;
  final String date;

  @override
  bool operator ==(Object o) =>
      o is PlannedSession &&
      o.groupId == groupId &&
      o.scheduleId == scheduleId &&
      o.date == date &&
      o.startMinutes == startMinutes &&
      o.endMinutes == endMinutes;

  @override
  int get hashCode => Object.hash(groupId, scheduleId, date, startMinutes, endMinutes);

  @override
  String toString() => '$date g$groupId $startMinutes-$endMinutes';
}

abstract final class ScheduleGenerator {
  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// All sessions the [rules] produce for the days in [from] (inclusive) .. [toExclusive].
  static List<PlannedSession> plan(Iterable<ScheduleRule> rules, DateTime from, DateTime toExclusive) {
    final out = <PlannedSession>[];
    // DateTime(y, m, d + 1) instead of Duration(days: 1): immune to DST shifts of the device zone.
    for (var d = DateTime(from.year, from.month, from.day);
        d.isBefore(toExclusive);
        d = DateTime(d.year, d.month, d.day + 1)) {
      final iso = _iso(d);
      for (final r in rules) {
        if (r.weekday != d.weekday) continue;
        if (iso.compareTo(r.validFrom) < 0) continue;
        if (r.validTo != null && iso.compareTo(r.validTo!) > 0) continue;
        out.add(PlannedSession(r.groupId, r.id, iso, r.startMinutes, r.endMinutes));
      }
    }
    return out;
  }
}
