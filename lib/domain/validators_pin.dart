import '../core/constants/business_rules.dart';
import '../core/l10n/strings.dart';

/// PIN format rules, used by the first-run setup screen. Pure Dart.
abstract final class PinRules {
  static String? validate(String pin) {
    if (!RegExp(r'^[0-9]+$').hasMatch(pin) || pin.length < BusinessRules.pinMinLength || pin.length > BusinessRules.pinMaxLength) {
      return S.pinInvalidLength;
    }
    if (isTooWeak(pin)) return S.pinTooWeak;
    return null;
  }

  /// 0000, 1111, 1234, 4321 ...
  static bool isTooWeak(String pin) {
    if (pin.split('').toSet().length == 1) return true;
    var asc = true, desc = true;
    for (var i = 1; i < pin.length; i++) {
      final d = pin.codeUnitAt(i) - pin.codeUnitAt(i - 1);
      if (d != 1) asc = false;
      if (d != -1) desc = false;
    }
    return asc || desc;
  }
}
