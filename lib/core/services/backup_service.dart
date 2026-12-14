import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../data/database/app_database.dart';
import '../../data/database/connection.dart';
import '../errors/app_exception.dart';
import '../security/secure_key_store.dart';

/// Encrypted backup / restore of the whole school database.
///
/// * Backup: `VACUUM INTO` writes a consistent snapshot, which is then re-keyed with a passphrase the
///   teacher chooses (the device key lives in the Keychain/Keystore and does not move to another phone).
/// * Restore: the picked file is verified with its passphrase, re-keyed to THIS device's key and
///   staged; it replaces the live database the next time the app starts ([applyPendingRestore]),
///   because the open database cannot be swapped safely while the app is running.
///
/// Needs real-device testing on Android and iOS (see docs/TEST_PLAN.md).
class BackupService {
  BackupService(this._db, this._keys);
  final AppDatabase _db;
  final SecureKeyStore _keys;

  static const _pendingName = 'restore_pending.db';
  static const minPassphraseLength = 8;

  static String _q(String s) => s.replaceAll("'", "''");

  Future<File> createBackup(String passphrase) async {
    if (passphrase.length < minPassphraseLength) {
      throw const AppException('كلمة السر يجب ألا تقل عن 8 أحرف');
    }
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'exports'));
    await dir.create(recursive: true);
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final out = File(p.join(dir.path, 'omar_school_backup_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}.omqbak'));
    if (await out.exists()) await out.delete();

    await _db.customStatement('VACUUM INTO ?', [out.path]);

    final deviceKey = await _keys.getOrCreateDatabaseKey();
    // Depending on the cipher build, VACUUM INTO keeps the source key or writes plain SQLite: handle both.
    final keepsKey = _opens(out.path, deviceKey);
    _rekey(out.path, currentKey: keepsKey ? deviceKey : null, newKey: passphrase);

    if (!_opens(out.path, passphrase, requireTable: 'students')) {
      await out.delete();
      throw const AppException('تعذّر إنشاء نسخة احتياطية صالحة');
    }
    return out;
  }

  /// Verifies [picked] with [passphrase] and stages it for the next start.
  Future<void> stageRestore(File picked, String passphrase, {required int maxSchemaVersion}) async {
    final support = await getApplicationSupportDirectory();
    final pending = File(p.join(support.path, _pendingName));
    if (await pending.exists()) await pending.delete();
    await picked.copy(pending.path);

    Future<Never> fail(String message) async {
      if (await pending.exists()) await pending.delete();
      throw AppException(message);
    }

    if (!_opens(pending.path, passphrase, requireTable: 'students')) {
      await fail('كلمة السر غير صحيحة أو الملف ليس نسخة احتياطية لهذا التطبيق');
    }
    final version = _userVersion(pending.path, passphrase);
    if (version > maxSchemaVersion) await fail('هذه النسخة أنشأها إصدار أحدث من التطبيق. حدّثي التطبيق أولاً');

    _rekey(pending.path, currentKey: passphrase, newKey: await _keys.getOrCreateDatabaseKey());
  }

  /// Call BEFORE the database is opened (main()). Keeps the previous database as a safety copy.
  static Future<bool> applyPendingRestore() async {
    final support = await getApplicationSupportDirectory();
    final pending = File(p.join(support.path, _pendingName));
    if (!await pending.exists()) return false;
    final live = File(p.join(support.path, kDatabaseFileName));
    if (await live.exists()) {
      final safety = File('${live.path}.before_restore');
      if (await safety.exists()) await safety.delete();
      await live.rename(safety.path);
    }
    for (final suffix in const ['-wal', '-shm', '-journal']) {
      final f = File('${live.path}$suffix');
      if (await f.exists()) await f.delete();
    }
    await pending.rename(live.path);
    return true;
  }

  // ------------------------------------------------------------------ low-level helpers
  static bool _opens(String path, String key, {String? requireTable}) {
    final db = sqlite3.open(path);
    try {
      db.execute("PRAGMA key = '${_q(key)}';");
      db.select('SELECT count(*) FROM sqlite_master;');
      if (requireTable != null) db.select('SELECT count(*) FROM $requireTable;');
      return true;
    } on SqliteException {
      return false;
    } finally {
      db.close();
    }
  }

  static int _userVersion(String path, String key) {
    final db = sqlite3.open(path);
    try {
      db.execute("PRAGMA key = '${_q(key)}';");
      return db.select('PRAGMA user_version;').first.values.first as int;
    } finally {
      db.close();
    }
  }

  /// currentKey == null means the file is plain SQLite and gets encrypted with [newKey].
  static void _rekey(String path, {required String? currentKey, required String newKey}) {
    final db = sqlite3.open(path);
    try {
      if (currentKey != null) db.execute("PRAGMA key = '${_q(currentKey)}';");
      db.execute("PRAGMA rekey = '${_q(newKey)}';");
    } finally {
      db.close();
    }
  }
}
