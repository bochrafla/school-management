import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import 'schema_extras.dart';
import 'seed/default_data.dart';
import 'seed/quran_seeder.dart';
import 'tables.dart';

part 'app_database.g.dart'; // generated: dart run build_runner build

@DriftDatabase(tables: [
  Teachers,
  ProgressLevels,
  QuranSurahs,
  QuranAyahs,
  QuranJuz,
  QuranJuzAyahs,
  LearningGroups,
  GroupSchedules,
  Students,
  GroupMemberships,
  Sessions,
  SessionStudents,
  AttendanceRecords,
  MemorizationRecords,
  RevisionRecords,
  SubscriptionPeriods,
  Payments,
  Notifications,
  SyncQueue,
  AppSettings,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Bump together with a step in [migration].onUpgrade, and re-export the schema
  /// (`dart run drift_dev schema dump ...`) so migrations can be tested.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          for (final statement in kSchemaExtraStatements) {
            await customStatement(statement);
          }
          await QuranSeeder(this).seed();
          await DefaultData.seed(this);
        },
        onUpgrade: (m, from, to) async {
          // v1 is the first release: nothing to upgrade yet.
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
