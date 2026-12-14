import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'pin_hasher.dart';

/// Keeps the database encryption key in the iOS Keychain / Android Keystore-backed storage.
/// The key is random (256 bits), generated on first launch, never shown and never leaves the device.
class SecureKeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
            );

  final FlutterSecureStorage _storage;
  static const _dbKeyName = 'omar_school_db_key_v1';

  Future<String> getOrCreateDatabaseKey() async {
    final existing = await _storage.read(key: _dbKeyName);
    if (existing != null && existing.length == 64) return existing;
    final random = Random.secure();
    final key = PinHasher.toHex(List<int>.generate(32, (_) => random.nextInt(256)));
    await _storage.write(key: _dbKeyName, value: key);
    return key;
  }
}
