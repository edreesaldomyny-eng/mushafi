import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import '../domain/quran_entities.dart';
import 'surah_metadata.dart';

class QuranRepository {
  List<SurahEntity>? _cache;
  Map<String, AyahEntity>? _ayahMap;

  Future<List<SurahEntity>> loadAllSurahs() async {
    if (_cache != null) return _cache!;
    final xmlStr = await rootBundle.loadString('assets/quran/quran-uthmani.xml');
    return parseXmlString(xmlStr);
  }

  List<SurahEntity> parseXmlString(String xmlStr) {
    final doc = XmlDocument.parse(xmlStr);
    final surahs = <SurahEntity>[];
    final map = <String, AyahEntity>{};

    for (final sNode in doc.findAllElements('sura')) {
      final sNum = int.parse(sNode.getAttribute('index')!);
      final sName = sNode.getAttribute('name')!;
      final meta = kSurahMeta[sNum - 1] as Map;
      final ayahs = <AyahEntity>[];

      for (final aNode in sNode.findAllElements('aya')) {
        final aNum = int.parse(aNode.getAttribute('index')!);
        final entity = AyahEntity(
          surahNumber: sNum,
          surahName: sName,
          ayahNumber: aNum,
          text: aNode.getAttribute('text')!,
        );
        ayahs.add(entity);
        map['$sNum:$aNum'] = entity;
      }
      surahs.add(SurahEntity(
        number: sNum,
        name: sName,
        isMeccan: meta['m'] as bool,
        startPage: meta['p'] as int,
        ayahs: ayahs,
      ));
    }
    _cache = surahs;
    _ayahMap = map;
    return surahs;
  }

  Future loadPageData(int pageNumber) async {
    await loadAllSurahs();
    final pad = pageNumber.toString().padLeft(3, '0');
    final raw = await rootBundle.loadString('assets/mushaf/pages/page-$pad.json');
    final decoded = json.decode(raw) as Map;
    return {'layout': decoded, 'ayahMap': _ayahMap!};
  }
}
