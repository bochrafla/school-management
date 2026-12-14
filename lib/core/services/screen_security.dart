import 'package:flutter/services.dart';

/// Hides the app content from screenshots / screen recording (Android FLAG_SECURE) and from the app
/// switcher preview. Needs the small native handler described in docs/PLATFORM_SETUP.md; without it
/// the call is a harmless no-op (the app never crashes because of it).
abstract final class ScreenSecurity {
  static const _channel = MethodChannel('dz.omarquran.school/screen_security');

  static Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setSecure', {'enabled': enabled});
    } on MissingPluginException {
      // native handler not installed: nothing to do
    } on PlatformException {
      // ignore: the app works without it
    }
  }
}
