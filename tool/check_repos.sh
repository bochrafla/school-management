#!/bin/sh
# Type-checks the data layer (Db helper + repositories) against a stub of the Drift API.
# Usage: PATH=/path/to/dart/bin:$PATH sh tool/check_repos.sh
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
mkdir -p "$TMP/lib" "$TMP/stubs"
cp -r "$ROOT/tool/stubs/drift" "$TMP/stubs/drift"
mkdir -p "$TMP/lib/core"
for d in constants errors l10n utils; do cp -r "$ROOT/lib/core/$d" "$TMP/lib/core/$d"; done
cp -r "$ROOT/lib/domain" "$TMP/lib/domain"
mkdir -p "$TMP/lib/data/database" "$TMP/lib/data/repositories" "$TMP/lib/data/sql"
cp "$ROOT/lib/data/models.dart" "$ROOT/lib/data/db_helpers.dart" "$TMP/lib/data/"
cp "$ROOT/lib/data/sql/queries.dart" "$TMP/lib/data/sql/"
mkdir -p "$TMP/lib/data/database/seed"
cp "$ROOT/lib/data/database/seed/quran_seed_data.dart" "$TMP/lib/data/database/seed/"
for r in groups students sessions attendance_reports progress payments reports dashboard; do
  cp "$ROOT/lib/data/repositories/${r}_repository.dart" "$TMP/lib/data/repositories/"
done
# stand-ins for the generated database and the two repositories that use Drift's typed API
cat > "$TMP/lib/data/database/app_database.dart" << 'D'
import 'package:drift/drift.dart';
class AppDatabase extends GeneratedDatabase {
  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];
  TableInfo<Table, dynamic> get students => throw UnimplementedError();
  TableInfo<Table, dynamic> get learningGroups => throw UnimplementedError();
  TableInfo<Table, dynamic> get sessions => throw UnimplementedError();
  TableInfo<Table, dynamic> get payments => throw UnimplementedError();
  TableInfo<Table, dynamic> get subscriptionPeriods => throw UnimplementedError();
  TableInfo<Table, dynamic> get attendanceRecords => throw UnimplementedError();
}
D
cat > "$TMP/lib/data/repositories/settings_repository.dart" << 'D'
class SettingsRepository {
  Future<String?> get(String key) async => null;
  Future<int> getInt(String key, {required int fallback}) async => fallback;
  Future<void> set(String key, String value) async {}
}
D
cat > "$TMP/pubspec.yaml" << 'Y'
name: omar_quran_school
publish_to: none
environment:
  sdk: ^3.0.0
dependencies:
  drift:
    path: stubs/drift
Y
cd "$TMP"
dart pub get --offline >/dev/null 2>&1 || dart pub get >/dev/null
dart analyze --fatal-warnings lib
