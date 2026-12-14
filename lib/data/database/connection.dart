import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// File name of the encrypted database inside the application-support directory.
const String kDatabaseFileName = 'omar_school.db';

/// Opens the encrypted on-device database (SQLite3MultipleCiphers, enabled by the `hooks:` block
/// in pubspec.yaml). The key lives in the Keychain / Android Keystore (see SecureKeyStore).
///
/// If the cipher is missing the app refuses to start rather than silently writing plaintext.
QueryExecutor openEncryptedExecutor(String key) {
  return LazyDatabase(() async {
    // Application *support* dir: private to the app, not user-visible.
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, kDatabaseFileName));
    return NativeDatabase.createInBackground(
      file,
      setup: (raw) {
        if (!_hasCipher(raw)) {
          throw StateError(
              'SQLite3MultipleCiphers is not linked: check the `hooks:` block in pubspec.yaml.');
        }
        raw.execute("PRAGMA key = '${key.replaceAll("'", "''")}';");
        // Fail fast on a wrong key / corrupted file.
        raw.select('SELECT count(*) FROM sqlite_master;');
      },
    );
  });
}

bool _hasCipher(sqlite.Database db) => db.select('PRAGMA cipher;').isNotEmpty;
