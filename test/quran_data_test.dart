import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushafi/features/quran/data/quran_repository.dart';

void main() {
  test('Verify 114 Surahs, 6236 Ayahs, Sequence, and Sample Surahs', () {
    final xmlStr = File('assets/quran/quran-uthmani.xml').readAsStringSync();
    final repo = QuranRepository();
    final surahs = repo.parseXmlString(xmlStr);

    expect(surahs.length, 114);
    final totalAyahs = surahs.fold<int>(0, (sum, s) => sum + s.ayahs.length);
    expect(totalAyahs, 6236);

    for (int i = 0; i < 114; i++) {
      expect(surahs[i].number, i + 1);
      for (int j = 0; j < surahs[i].ayahs.length; j++) {
        expect(surahs[i].ayahs[j].ayahNumber, j + 1);
      }
    }

    expect(surahs[0].ayahs.length, 7);
    expect(surahs[1].ayahs.length, 286);
    expect(surahs[107].ayahs.length, 3);
  });

  test('Verify 604 Madinah Mushaf Page JSON Files Exist and Have Lines', () {
    for (int p = 1; p <= 604; p++) {
      final pad = p.toString().padLeft(3, '0');
      final file = File('assets/mushaf/pages/page-$pad.json');
      expect(file.existsSync(), true, reason: 'Missing page-$pad.json');
      final data = json.decode(file.readAsStringSync()) as Map;
      expect((data['lines'] as List).isNotEmpty, true);
    }
  });
}
