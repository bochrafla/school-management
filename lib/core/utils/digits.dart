/// Teachers may type Arabic-Indic digits (٠١٢٣) or Latin ones: store and search with Latin only.
abstract final class Digits {
  static const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  static const _extended = '۰۱۲۳۴۵۶۷۸۹';

  static String toLatin(String input) {
    final b = StringBuffer();
    for (final r in input.runes) {
      final c = String.fromCharCode(r);
      var i = _arabicIndic.indexOf(c);
      if (i < 0) i = _extended.indexOf(c);
      b.write(i >= 0 ? '$i' : c);
    }
    return b.toString();
  }
}
