import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/security/secure_key_store.dart';
import '../core/services/backup_service.dart';
import '../core/services/export_service.dart';
import '../data/database/app_database.dart';
import '../data/db_helpers.dart';
import '../data/models.dart';
import '../data/repositories/attendance_reports_repository.dart';
import '../data/repositories/dashboard_repository.dart';
import '../data/repositories/groups_repository.dart';
import '../data/repositories/payments_repository.dart';
import '../data/repositories/progress_repository.dart';
import '../data/repositories/reports_repository.dart';
import '../data/repositories/sessions_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/students_repository.dart';
import '../data/repositories/teachers_repository.dart';
import '../domain/enums.dart';
import '../features/auth/auth_controller.dart';

/// Overridden in main() with the opened (encrypted) database, and in tests with an in-memory one.
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('databaseProvider must be overridden'));

// ---------------------------------------------------------------- repositories
final dbProvider = Provider((ref) => Db(ref.watch(databaseProvider)));
final settingsRepositoryProvider = Provider((ref) => SettingsRepository(ref.watch(databaseProvider)));
final teachersRepositoryProvider = Provider((ref) => TeachersRepository(ref.watch(databaseProvider)));
final groupsRepositoryProvider = Provider((ref) => GroupsRepository(ref.watch(dbProvider)));
final studentsRepositoryProvider = Provider((ref) => StudentsRepository(ref.watch(dbProvider), ref.watch(groupsRepositoryProvider)));
final sessionsRepositoryProvider = Provider((ref) => SessionsRepository(ref.watch(dbProvider)));
final attendanceReportsProvider = Provider((ref) => AttendanceReportsRepository(ref.watch(dbProvider)));
final progressRepositoryProvider = Provider((ref) => ProgressRepository(ref.watch(dbProvider)));
final paymentsRepositoryProvider = Provider((ref) => PaymentsRepository(ref.watch(dbProvider), ref.watch(settingsRepositoryProvider)));
final dashboardRepositoryProvider = Provider((ref) => DashboardRepository(ref.watch(databaseProvider)));
final reportsRepositoryProvider = Provider((ref) => ReportsRepository(
      ref.watch(dbProvider),
      ref.watch(studentsRepositoryProvider),
      ref.watch(progressRepositoryProvider),
      ref.watch(attendanceReportsProvider),
      ref.watch(paymentsRepositoryProvider),
      ref.watch(settingsRepositoryProvider),
    ));
final exportServiceProvider = Provider((ref) => ExportService());
final secureKeyStoreProvider = Provider((ref) => SecureKeyStore());
final backupServiceProvider = Provider((ref) => BackupService(ref.watch(databaseProvider), ref.watch(secureKeyStoreProvider)));

/// The signed-in teacher (null while locked / during setup).
final currentTeacherProvider = Provider<Teacher?>((ref) {
  final auth = ref.watch(authControllerProvider).value;
  return auth is AuthUnlocked ? auth.teacher : null;
});

// ---------------------------------------------------------------- query keys (value equality)
class SessionQuery {
  const SessionQuery(this.from, this.to, {this.groupId});
  final DateTime from, to;
  final int? groupId;
  @override
  bool operator ==(Object o) => o is SessionQuery && o.from == from && o.to == to && o.groupId == groupId;
  @override
  int get hashCode => Object.hash(from, to, groupId);
}

class AbsenceQuery {
  const AbsenceQuery(this.category, this.month, {this.groupId, this.sessionId, this.kind = 'all'});
  final StudentCategory category;
  final DateTime month;
  final int? groupId, sessionId;
  final String kind;
  @override
  bool operator ==(Object o) =>
      o is AbsenceQuery && o.category == category && o.month == month && o.groupId == groupId && o.sessionId == sessionId && o.kind == kind;
  @override
  int get hashCode => Object.hash(category, month, groupId, sessionId, kind);
}

class PeriodQuery {
  const PeriodQuery(this.month, {this.status = 'all', this.search = ''});
  final DateTime month;
  final String status, search;
  @override
  bool operator ==(Object o) => o is PeriodQuery && o.month == month && o.status == status && o.search == search;
  @override
  int get hashCode => Object.hash(month, status, search);
}

// ---------------------------------------------------------------- students & groups
final studentListProvider = StreamProvider.autoDispose.family<List<StudentRow>, StudentFilter>(
    (ref, f) => ref.watch(studentsRepositoryProvider).watchList(f));
final studentDetailProvider =
    StreamProvider.autoDispose.family<StudentDetail?, int>((ref, id) => ref.watch(studentsRepositoryProvider).watchDetail(id));
final studentMembershipsProvider =
    StreamProvider.autoDispose.family<List<MembershipRow>, int>((ref, id) => ref.watch(studentsRepositoryProvider).watchMemberships(id));

final groupsProvider = StreamProvider.autoDispose<List<GroupRow>>((ref) => ref.watch(groupsRepositoryProvider).watchGroups());
final groupProvider = StreamProvider.autoDispose.family<GroupRow?, int>((ref, id) => ref.watch(groupsRepositoryProvider).watchGroup(id));
final groupMembersProvider =
    StreamProvider.autoDispose.family<List<MemberRow>, int>((ref, id) => ref.watch(groupsRepositoryProvider).watchMembers(id));
final groupSchedulesProvider =
    StreamProvider.autoDispose.family<List<ScheduleItem>, int>((ref, id) => ref.watch(groupsRepositoryProvider).watchSchedules(id));

// ---------------------------------------------------------------- sessions & attendance
final sessionsRangeProvider = StreamProvider.autoDispose.family<List<SessionRow>, SessionQuery>(
    (ref, q) => ref.watch(sessionsRepositoryProvider).watchRange(q.from, q.to, groupId: q.groupId));
final sessionDetailProvider =
    StreamProvider.autoDispose.family<SessionDetail?, int>((ref, id) => ref.watch(sessionsRepositoryProvider).watchSession(id));
final rosterProvider =
    StreamProvider.autoDispose.family<List<RosterEntry>, int>((ref, id) => ref.watch(sessionsRepositoryProvider).watchRoster(id));

final attendanceSummaryProvider = StreamProvider.autoDispose.family<Map<StudentCategory, AttendanceCounts>, ({DateTime month, int? groupId})>(
    (ref, q) => ref.watch(attendanceReportsProvider).watchSummary(q.month, groupId: q.groupId));
final absencePerStudentProvider = StreamProvider.autoDispose.family<List<AbsenceStudentRow>, AbsenceQuery>(
    (ref, q) => ref.watch(attendanceReportsProvider).watchPerStudent(q.category, q.month, groupId: q.groupId));
final absenceDetailsProvider = StreamProvider.autoDispose.family<List<AbsenceDetail>, AbsenceQuery>((ref, q) =>
    ref.watch(attendanceReportsProvider).watchDetails(q.category, q.month, groupId: q.groupId, sessionId: q.sessionId, kind: q.kind));
final absenceSessionsProvider = FutureProvider.autoDispose.family<List<SessionPick>, ({StudentCategory category, DateTime month})>(
    (ref, q) => ref.watch(attendanceReportsProvider).sessions(q.category, q.month));
final studentAttendanceProvider =
    StreamProvider.autoDispose.family<AttendanceCounts, int>((ref, id) => ref.watch(attendanceReportsProvider).watchStudent(id));

// ---------------------------------------------------------------- Quran progress
final surahsProvider = FutureProvider<List<SurahInfo>>((ref) => ref.watch(progressRepositoryProvider).surahs());
final levelsProvider =
    StreamProvider.autoDispose.family<List<LevelItem>, LevelKind>((ref, k) => ref.watch(progressRepositoryProvider).watchLevels(k));
final studentHistoryProvider =
    StreamProvider.autoDispose.family<List<ProgressItem>, int>((ref, id) => ref.watch(progressRepositoryProvider).watchStudentHistory(id));
final sessionStudentProgressProvider = StreamProvider.autoDispose.family<List<SessionProgressItem>, ({int sessionId, int studentId})>(
    (ref, q) => ref.watch(progressRepositoryProvider).watchSessionStudent(q.sessionId, q.studentId));
final recentProgressProvider =
    StreamProvider.autoDispose.family<List<RecentProgress>, String>((ref, kind) => ref.watch(progressRepositoryProvider).watchRecent(kind: kind));

/// Re-computed whenever the student's history changes.
final juzCoverageProvider = FutureProvider.autoDispose.family<List<JuzCoverage>, ({int studentId, bool memorization})>((ref, q) async {
  ref.watch(studentHistoryProvider(q.studentId));
  return ref.watch(progressRepositoryProvider).juzCoverage(q.studentId, memorization: q.memorization);
});
final monthlyProgressProvider = StreamProvider.autoDispose.family<List<MonthValue>, ({bool memorization, int? studentId})>(
    (ref, q) => ref.watch(progressRepositoryProvider).watchMonthly(memorization: q.memorization, studentId: q.studentId));

// ---------------------------------------------------------------- payments
final paymentsMonthProvider = StreamProvider.autoDispose.family<List<PeriodRow>, PeriodQuery>(
    (ref, q) => ref.watch(paymentsRepositoryProvider).watchMonth(q.month, status: q.status, search: q.search));
final paymentsSummaryProvider =
    StreamProvider.autoDispose.family<MonthSummary, DateTime>((ref, m) => ref.watch(paymentsRepositoryProvider).watchSummary(m));
final studentPaymentsProvider =
    StreamProvider.autoDispose.family<List<PaymentRecord>, int>((ref, id) => ref.watch(paymentsRepositoryProvider).watchStudentPayments(id));
final studentPeriodsProvider =
    StreamProvider.autoDispose.family<List<PeriodSummary>, int>((ref, id) => ref.watch(paymentsRepositoryProvider).watchStudentPeriods(id));
final incomeTrendProvider = StreamProvider.autoDispose<List<MonthValue>>((ref) => ref.watch(paymentsRepositoryProvider).watchIncomeTrend());

// ---------------------------------------------------------------- dashboard
final dashboardStatsProvider = StreamProvider.autoDispose<DashboardStats>(
  (ref) => ref.watch(dashboardRepositoryProvider).watchStats(DateTime.now()),
);
final upcomingSessionsProvider =
    StreamProvider.autoDispose<List<UpcomingSession>>((ref) => ref.watch(dashboardRepositoryProvider).watchUpcoming(DateTime.now()));
final recentActivityProvider = StreamProvider.autoDispose<List<ActivityItem>>((ref) => ref.watch(dashboardRepositoryProvider).watchRecent());
final attendanceTrendProvider =
    StreamProvider.autoDispose<List<AttendanceTrendPoint>>((ref) => ref.watch(dashboardRepositoryProvider).watchAttendanceTrend());

// ---------------------------------------------------------------- extras
/// Absences per month after which a student is flagged as "repeatedly absent" (setting, default 3).
final absenceThresholdProvider = FutureProvider.autoDispose<int>(
    (ref) => ref.watch(settingsRepositoryProvider).getInt('repeated_absence_threshold', fallback: 3));

final studentMonthAttendanceProvider = StreamProvider.autoDispose.family<AttendanceCounts, ({int studentId, DateTime month})>((ref, q) =>
    ref.watch(attendanceReportsProvider).watchStudent(q.studentId, from: DateTime(q.month.year, q.month.month, 1), toExclusive: DateTime(q.month.year, q.month.month + 1, 1)));
