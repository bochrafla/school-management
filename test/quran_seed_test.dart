import 'package:flutter_test/flutter_test.dart';
import 'package:omar_quran_school/data/database/seed/quran_seed_data.dart';

void main() {
  test('canonical structure: 114 surahs, 6236 ayahs', () {
    expect(kSurahSeeds, hasLength(114));
    expect([for (final s in kSurahSeeds) s.id], List.generate(114, (i) => i + 1));
    expect(kSurahSeeds.fold<int>(0, (sum, s) => sum + s.ayahCount), kTotalAyahs);
    expect(kTotalAyahs, 6236);
  });

  test('well-known surah lengths', () {
    int n(int id) => kSurahSeeds[id - 1].ayahCount;
    expect(n(1), 7); // الفاتحة
    expect(n(2), 286); // البقرة
    expect(n(36), 83); // يس
    expect(n(67), 30); // الملك
    expect(n(112), 4); // الإخلاص
    expect(n(114), 6); // الناس
  });

  test('30 juz start inside real ayahs, in strictly increasing order', () {
    expect(kJuzStarts, hasLength(30));
    expect(kJuzStarts.first, (1, 1));
    for (var i = 0; i < kJuzStarts.length; i++) {
      final (surah, ayah) = kJuzStarts[i];
      expect(ayah, inInclusiveRange(1, kSurahSeeds[surah - 1].ayahCount));
      if (i > 0) {
        final (ps, pa) = kJuzStarts[i - 1];
        expect(surah > ps || (surah == ps && ayah > pa), isTrue, reason: 'juz ${i + 1} must start after juz $i');
      }
    }
  });
}
