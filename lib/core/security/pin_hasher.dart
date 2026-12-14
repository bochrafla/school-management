import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 (RFC 8018). Verified against published test vectors in
/// test/pin_hasher_test.dart.
Uint8List pbkdf2HmacSha256(List<int> password, List<int> salt, int iterations, int length) {
  const hLen = 32;
  final hmac = Hmac(sha256, password);
  final blocks = (length + hLen - 1) ~/ hLen;
  final out = Uint8List(blocks * hLen);
  for (var i = 1; i <= blocks; i++) {
    final index = [(i >> 24) & 0xff, (i >> 16) & 0xff, (i >> 8) & 0xff, i & 0xff];
    var u = hmac.convert([...salt, ...index]).bytes;
    final t = Uint8List.fromList(u);
    for (var j = 1; j < iterations; j++) {
      u = hmac.convert(u).bytes;
      for (var k = 0; k < hLen; k++) {
        t[k] ^= u[k];
      }
    }
    out.setRange((i - 1) * hLen, i * hLen, t);
  }
  return Uint8List.sublistView(out, 0, length);
}

/// Hashes the teacher's PIN. A 4-6 digit PIN has little entropy, so its real protection is the
/// lock-out after repeated failures plus the device-bound database key; the KDF only makes a
/// stolen database file harder to brute-force.
abstract final class PinHasher {
  static const int defaultIterations = 100000;

  static Uint8List newSalt([int length = 16]) {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }

  static String toHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List fromHex(String hex) => Uint8List.fromList(
      [for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)]);

  /// Runs in a background isolate so the UI never stutters.
  static Future<String> hash(String pin, {required Uint8List salt, int iterations = defaultIterations}) {
    final pinBytes = utf8.encode(pin);
    return Isolate.run(() => toHex(pbkdf2HmacSha256(pinBytes, salt, iterations, 32)));
  }

  static Future<bool> verify(
    String pin, {
    required String hashHex,
    required String saltHex,
    required int iterations,
  }) async {
    final candidate = await hash(pin, salt: fromHex(saltHex), iterations: iterations);
    return _constantTimeEquals(candidate, hashHex);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
