import 'package:drift/drift.dart';

import '../app_database.dart';
import 'quran_seed_data.dart';

/// Fills the canonical Quran structure on first run: 114 surahs, 6236 ayahs, 30 juz and the
/// ayah->juz mapping. Pure structure (no Quranic text): the optional text/page import fills
/// `quran_ayahs.text_uthmani` / `page` from an authenticated source (see docs/ARCHITECTURE.md).
class QuranSeeder {
  QuranSeeder(this.db);
  final AppDatabase db;

  Future<void> seed() async {
    final surahRows = <QuranSurahsCompanion>[];
    final ayahRows = <QuranAyahsCompanion>[];
    final mapRows = <QuranJuzAyahsCompanion>[];

    var globalId = 0;
    var juz = 0; // number of juz started so far
    for (final s in kSurahSeeds) {
      surahRows.add(QuranSurahsCompanion.insert(id: Value(s.id), nameAr: s.nameAr, ayahCount: s.ayahCount));
      for (var a = 1; a <= s.ayahCount; a++) {
        globalId++;
        while (juz < kJuzStarts.length && _atOrAfter(s.id, a, kJuzStarts[juz])) {
          juz++;
        }
        ayahRows.add(QuranAyahsCompanion.insert(id: Value(globalId), surahId: s.id, ayahNumber: a));
        mapRows.add(QuranJuzAyahsCompanion.insert(ayahId: Value(globalId), juzId: juz));
      }
    }
    assert(globalId == kTotalAyahs, 'Quran seed must contain exactly $kTotalAyahs ayahs');

    final juzRows = <QuranJuzCompanion>[];
    for (var i = 0; i < kJuzStarts.length; i++) {
      final (startSurah, startAyah) = kJuzStarts[i];
      final (endSurah, endAyah) = i + 1 < kJuzStarts.length
          ? _previousAyah(kJuzStarts[i + 1])
          : (kSurahSeeds.last.id, kSurahSeeds.last.ayahCount);
      juzRows.add(QuranJuzCompanion.insert(
        id: Value(i + 1),
        startSurahId: startSurah,
        startAyah: startAyah,
        endSurahId: endSurah,
        endAyah: endAyah,
      ));
    }

    // Order matters because of foreign keys: surahs -> ayahs -> juz -> mapping.
    await db.batch((b) {
      b.insertAll(db.quranSurahs, surahRows);
      b.insertAll(db.quranAyahs, ayahRows);
      b.insertAll(db.quranJuz, juzRows);
      b.insertAll(db.quranJuzAyahs, mapRows);
    });
  }

  static bool _atOrAfter(int surah, int ayah, (int, int) start) =>
      surah > start.$1 || (surah == start.$1 && ayah >= start.$2);

  static (int, int) _previousAyah((int, int) pos) {
    if (pos.$2 > 1) return (pos.$1, pos.$2 - 1);
    final prev = kSurahSeeds[pos.$1 - 2]; // surah ids are 1-based and contiguous
    return (prev.id, prev.ayahCount);
  }
}
