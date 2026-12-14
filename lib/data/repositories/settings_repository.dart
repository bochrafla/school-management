
import '../database/app_database.dart';

/// Typed access to `app_settings` (fee, sessions per subscription, week start, ...).
class SettingsRepository {
  SettingsRepository(this._db);
  final AppDatabase _db;

  Future<String?> get(String key) async {
    final row = await (_db.select(_db.appSettings)..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<int> getInt(String key, {required int fallback}) async =>
      int.tryParse(await get(key) ?? '') ?? fallback;

  Future<void> set(String key, String value) => _db.into(_db.appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
}
