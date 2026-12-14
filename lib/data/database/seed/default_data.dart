import 'package:drift/drift.dart';

import '../../../core/constants/business_rules.dart';
import '../../../domain/enums.dart';
import '../app_database.dart';

/// Defaults created together with a brand-new database. Settings, levels only: no fake people.
abstract final class DefaultData {
  static const memorizationLevels = ['مبتدئة', 'متوسطة', 'متقدمة', 'ممتازة'];
  static const revisionLevels = ['ضعيف', 'متوسط', 'جيد', 'ممتاز'];

  static Map<String, String> get settings => {
        'school_name': 'مدرسة عمر بن الخطاب',
        'school_timezone': 'Africa/Algiers', // sessions are school-local wall times
        'week_start_weekday': '6', // Saturday (DateTime.saturday)
        'subscription_fee_dzd': '${BusinessRules.defaultMonthlyFeeDzd}',
        'sessions_per_subscription': '${BusinessRules.defaultSessionsPerSubscription}',
        'repeated_absence_threshold': '${BusinessRules.repeatedAbsenceThreshold}',
        'receipt_counter': '0',
      };

  static Future<void> seed(AppDatabase db) async {
    await db.batch((b) {
      b.insertAll(db.progressLevels, [
        for (var i = 0; i < memorizationLevels.length; i++)
          ProgressLevelsCompanion.insert(
            kind: LevelKind.memorization,
            name: memorizationLevels[i],
            sortOrder: Value(i + 1),
            isDefault: const Value(true),
          ),
        for (var i = 0; i < revisionLevels.length; i++)
          ProgressLevelsCompanion.insert(
            kind: LevelKind.revision,
            name: revisionLevels[i],
            sortOrder: Value(i + 1),
            isDefault: const Value(true),
          ),
      ]);
      b.insertAll(db.appSettings, [
        for (final e in settings.entries) AppSettingsCompanion.insert(key: e.key, value: e.value),
      ]);
    });
  }
}
