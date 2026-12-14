import 'package:drift/drift.dart';

import 'database/app_database.dart';
import 'models.dart';

/// Thin wrapper over Drift's custom SQL API. All app SQL lives in `sql/queries.dart`.
///
/// Streams re-run whenever ANY table changes (`allTables`): simple and always correct, also for
/// effects done by triggers (e.g. payment -> subscription status). The database is small.
class Db {
  Db(this.db);
  final AppDatabase db;

  Set<TableInfo<Table, dynamic>> get _all => db.allTables.toSet();

  Future<List<DbRow>> rows(String sql, [List<Object?> args = const []]) async {
    final result = await db.customSelect(sql, variables: _vars(args)).get();
    return [for (final r in result) r.data];
  }

  Stream<List<DbRow>> watch(String sql, [List<Object?> args = const []]) {
    return db
        .customSelect(sql, variables: _vars(args), readsFrom: _all)
        .watch()
        .map((result) => [for (final r in result) r.data]);
  }

  /// UPDATE / DELETE / INSERT OR IGNORE: returns the number of affected rows.
  Future<int> run(String sql, [List<Object?> args = const []]) =>
      db.customUpdate(sql, variables: _vars(args), updates: _all);

  /// INSERT: returns the new row id.
  Future<int> insert(String sql, [List<Object?> args = const []]) =>
      db.customInsert(sql, variables: _vars(args), updates: _all);

  Future<T> tx<T>(Future<T> Function() body) => db.transaction(body);

  static List<Variable> _vars(List<Object?> args) => [for (final a in args) _v(a)];

  static Variable _v(Object? a) {
    if (a == null) return const Variable<String>(null);
    if (a is int) return Variable<int>(a);
    if (a is String) return Variable<String>(a);
    if (a is bool) return Variable<int>(a ? 1 : 0);
    if (a is double) return Variable<double>(a);
    throw ArgumentError('Unsupported SQL argument type: ${a.runtimeType}');
  }
}

/// SQL text with the progress table substituted (`@T`).
String forTable(String sql, bool memorization) =>
    sql.replaceAll('@T', memorization ? 'memorization_records' : 'revision_records');
