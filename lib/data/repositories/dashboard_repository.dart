import 'package:drift/drift.dart';

import '../../core/utils/iso_date.dart';
import '../database/app_database.dart';
import '../db_helpers.dart';
import '../models.dart';
import '../sql/queries.dart';

/// Every figure on the dashboard, computed live from the database (nothing hard-coded).
class DashboardStats {
  const DashboardStats({
    required this.totalStudents,
    required this.totalChildren,
    required this.totalWomen,
    required this.activeStudents,
    required this.totalGroups,
    required this.sessionsToday,
    required this.sessionsUpcoming,
    required this.monthlyIncomeDzd,
    required this.paidSubscriptions,
    required this.unpaidSubscriptions,
    required this.absencesTotal,
    required this.absencesWomen,
    required this.absencesChildren,
  });

  final int totalStudents;
  final int totalChildren; // girls (الأطفال)
  final int totalWomen;
  final int activeStudents;
  final int totalGroups;
  final int sessionsToday;
  final int sessionsUpcoming;
  final int monthlyIncomeDzd;
  final int paidSubscriptions;

  /// Active students whose subscription for this month is not fully paid (unpaid OR partial,
  /// including those with no billing row yet).
  final int unpaidSubscriptions;
  final int absencesTotal; // absent + excused
  final int absencesWomen;
  final int absencesChildren;
}

class DashboardRepository {
  DashboardRepository(this._db) : _q = Db(_db);
  final AppDatabase _db;
  final Db _q;

  Stream<List<UpcomingSession>> watchUpcoming(DateTime today, {int limit = 5}) => _q
      .watch(Q.upcomingSessions, [IsoDate.fromDateTime(today), limit])
      .map((rs) => rs.map(UpcomingSession.fromRow).toList());

  Stream<List<ActivityItem>> watchRecent({int limit = 8}) =>
      _q.watch(Q.recentActivity, [limit]).map((rs) => rs.map(ActivityItem.fromRow).toList());

  Stream<List<AttendanceTrendPoint>> watchAttendanceTrend({int months = 6}) {
    final now = DateTime.now();
    final from = IsoDate.fromDateTime(DateTime(now.year, now.month - (months - 1), 1));
    return _q.watch(Q.attendanceTrend, [from]).map((rs) => rs.map(AttendanceTrendPoint.fromRow).toList());
  }

  static const _sql = '''
SELECT
  (SELECT COUNT(*) FROM students WHERE deleted_at IS NULL) AS total_students,
  (SELECT COUNT(*) FROM students WHERE deleted_at IS NULL AND category = 'child') AS total_children,
  (SELECT COUNT(*) FROM students WHERE deleted_at IS NULL AND category = 'woman') AS total_women,
  (SELECT COUNT(*) FROM students WHERE deleted_at IS NULL AND status = 'active') AS active_students,
  (SELECT COUNT(*) FROM learning_groups WHERE deleted_at IS NULL AND is_active = 1) AS total_groups,
  (SELECT COUNT(*) FROM sessions WHERE deleted_at IS NULL AND status <> 'cancelled' AND session_date = ?1) AS sessions_today,
  (SELECT COUNT(*) FROM sessions WHERE deleted_at IS NULL AND status = 'scheduled' AND session_date > ?1) AS sessions_upcoming,
  (SELECT COALESCE(SUM(amount), 0) FROM payments WHERE voided_at IS NULL AND paid_on >= ?2 AND paid_on < ?3) AS monthly_income,
  (SELECT COUNT(*) FROM subscription_periods sp JOIN students s ON s.id = sp.student_id
     WHERE sp.period = ?4 AND sp.status = 'paid' AND s.deleted_at IS NULL AND s.status = 'active') AS paid_subscriptions,
  (SELECT COUNT(*) FROM attendance a JOIN sessions se ON se.id = a.session_id
     WHERE a.status IN ('absent','excused') AND se.deleted_at IS NULL
       AND se.session_date >= ?2 AND se.session_date < ?3) AS absences_total,
  (SELECT COUNT(*) FROM attendance a JOIN sessions se ON se.id = a.session_id
     WHERE a.status IN ('absent','excused') AND a.student_category = 'woman' AND se.deleted_at IS NULL
       AND se.session_date >= ?2 AND se.session_date < ?3) AS absences_women,
  (SELECT COUNT(*) FROM attendance a JOIN sessions se ON se.id = a.session_id
     WHERE a.status IN ('absent','excused') AND a.student_category = 'child' AND se.deleted_at IS NULL
       AND se.session_date >= ?2 AND se.session_date < ?3) AS absences_children
''';

  Stream<DashboardStats> watchStats(DateTime now) {
    return _db
        .customSelect(
          _sql,
          variables: [
            Variable.withString(IsoDate.fromDateTime(now)), // ?1 today
            Variable.withString(IsoDate.firstOfMonth(now)), // ?2 month start
            Variable.withString(IsoDate.firstOfNextMonth(now)), // ?3 next month start
            Variable.withString(IsoDate.monthOf(now)), // ?4 'YYYY-MM'
          ],
          readsFrom: {
            _db.students,
            _db.learningGroups,
            _db.sessions,
            _db.payments,
            _db.subscriptionPeriods,
            _db.attendanceRecords,
          },
        )
        .watchSingle()
        .map(_map);
  }

  DashboardStats _map(QueryRow r) {
    final active = r.read<int>('active_students');
    final paid = r.read<int>('paid_subscriptions');
    return DashboardStats(
      totalStudents: r.read<int>('total_students'),
      totalChildren: r.read<int>('total_children'),
      totalWomen: r.read<int>('total_women'),
      activeStudents: active,
      totalGroups: r.read<int>('total_groups'),
      sessionsToday: r.read<int>('sessions_today'),
      sessionsUpcoming: r.read<int>('sessions_upcoming'),
      monthlyIncomeDzd: r.read<int>('monthly_income'),
      paidSubscriptions: paid,
      unpaidSubscriptions: active > paid ? active - paid : 0,
      absencesTotal: r.read<int>('absences_total'),
      absencesWomen: r.read<int>('absences_women'),
      absencesChildren: r.read<int>('absences_children'),
    );
  }
}
