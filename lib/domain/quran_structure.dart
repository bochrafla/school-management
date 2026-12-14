import '../data/database/seed/quran_seed_data.dart';

/// Quran lookups that need no database (derived from the validated seed constants).
abstract final class QuranStructure {
  /// Juz (1..30) that contains ayah [ayah] of surah [surahId].
  static int juzOf(int surahId, int ayah) {
    var juz = 1;
    for (var i = 0; i < kJuzStarts.length; i++) {
      final (s, a) = kJuzStarts[i];
      if (surahId > s || (surahId == s && ayah >= a)) {
        juz = i + 1;
      } else {
        break;
      }
    }
    return juz;
  }

  /// The ayah after (surah, ayah): used to pre-fill the next memorization at the student's position.
  static ({int surahId, int ayah}) next(int surahId, int ayah) {
    final count = kSurahSeeds[surahId - 1].ayahCount;
    if (ayah < count) return (surahId: surahId, ayah: ayah + 1);
    if (surahId < 114) return (surahId: surahId + 1, ayah: 1);
    return (surahId: 114, ayah: count);
  }
}
