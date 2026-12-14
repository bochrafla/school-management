import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omar_quran_school/core/security/pin_hasher.dart';
import 'package:omar_quran_school/domain/validators_pin.dart';

void main() {
  group('PBKDF2-HMAC-SHA256 published vectors (password="password", salt="salt")', () {
    final password = utf8.encode('password');
    final salt = utf8.encode('salt');

    test('1 iteration', () {
      expect(PinHasher.toHex(pbkdf2HmacSha256(password, salt, 1, 32)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
    });

    test('4096 iterations', () {
      expect(PinHasher.toHex(pbkdf2HmacSha256(password, salt, 4096, 32)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
    });
  });

  test('hash + verify round trip; wrong PIN fails', () async {
    final salt = PinHasher.newSalt();
    final hash = await PinHasher.hash('2468', salt: salt, iterations: 1000);
    final saltHex = PinHasher.toHex(salt);
    expect(await PinHasher.verify('2468', hashHex: hash, saltHex: saltHex, iterations: 1000), isTrue);
    expect(await PinHasher.verify('2469', hashHex: hash, saltHex: saltHex, iterations: 1000), isFalse);
  });

  test('salts are random', () {
    expect(PinHasher.toHex(PinHasher.newSalt()), isNot(PinHasher.toHex(PinHasher.newSalt())));
  });

  test('weak PINs are rejected', () {
    for (final weak in ['0000', '1111', '1234', '4321', '123456', '999999']) {
      expect(PinRules.isTooWeak(weak), isTrue, reason: weak);
    }
    for (final ok in ['2468', '1357', '4096', '582913']) {
      expect(PinRules.isTooWeak(ok), isFalse, reason: ok);
    }
  });
}
