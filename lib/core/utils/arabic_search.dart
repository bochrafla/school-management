/// Search that ignores diacritics and common letter variants, so "الاخلاص" finds "الإخلاص".
abstract final class ArabicSearch {
  static String normalize(String input) {
    final b = StringBuffer();
    for (final r in input.runes) {
      if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || r == 0x0640) continue; // tashkeel, dagger alef, tatweel
      switch (r) {
        case 0x0623 || 0x0625 || 0x0622 || 0x0671: // أ إ آ ٱ
          b.write('ا');
        case 0x0649: // ى
          b.write('ي');
        case 0x0629: // ة
          b.write('ه');
        default:
          b.writeCharCode(r);
      }
    }
    return b.toString().trim().toLowerCase();
  }

  static bool matches(String haystack, String query) {
    final q = normalize(query);
    return q.isEmpty || normalize(haystack).contains(q);
  }
}
