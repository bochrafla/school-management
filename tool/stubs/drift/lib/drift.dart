// Minimal STAND-IN for the parts of package:drift that the repositories use, so that tool/check_repos.sh
// can type-check them without Flutter or pub.dev. Signatures follow the real API.
class Table {}

class ResultSetImplementation<T, D> {}

class TableInfo<T extends Table, D> extends ResultSetImplementation<T, D> {}

class Variable<T extends Object> {
  const Variable(this.value);
  final T? value;
  static Variable<String> withString(String v) => Variable<String>(v);
}

class QueryRow {
  Map<String, dynamic> get data => {};
  T read<T>(String name) => throw UnimplementedError();
}

class Selectable<T> {
  Future<List<T>> get() => throw UnimplementedError();
  Stream<List<T>> watch() => throw UnimplementedError();
  Future<T> getSingle() => throw UnimplementedError();
  Stream<T> watchSingle() => throw UnimplementedError();
}

abstract class GeneratedDatabase {
  Iterable<TableInfo<Table, dynamic>> get allTables;
  Selectable<QueryRow> customSelect(String query,
          {List<Variable> variables = const [], Set<ResultSetImplementation> readsFrom = const {}}) =>
      throw UnimplementedError();
  Future<int> customUpdate(String query, {List<Variable> variables = const [], Set<TableInfo>? updates}) =>
      throw UnimplementedError();
  Future<int> customInsert(String query, {List<Variable> variables = const [], Set<TableInfo>? updates}) =>
      throw UnimplementedError();
  Future<T> transaction<T>(Future<T> Function() action) => throw UnimplementedError();
}
