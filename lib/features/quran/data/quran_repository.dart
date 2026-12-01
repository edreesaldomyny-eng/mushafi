import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../domain/quran_entities.dart';
import 'mushaf_package_manager.dart';
import 'surah_metadata.dart';

class QuranRepository {
  final MushafPackageManager _packageManager = MushafPackageManager();

  List<SurahEntity>? _cache;
  Map<String, AyahEntity>? _ayahMap;

  Future<List<SurahEntity>> loadAllSurahs() async {
    if (_cache != null) {
      return _cache!;
    }

    try {
      final xmlStr = await rootBundle.loadString(
        'assets/quran/quran-uthmani.xml',
      );

      return parseXmlString(xmlStr);
    } catch (e) {
      throw Exception('فشل تحميل بيانات القرآن الكريم: $e');
    }
  }

  List<SurahEntity> parseXmlString(String xmlStr) {
    final doc = XmlDocument.parse(xmlStr);
    final surahs = <SurahEntity>[];
    final map = <String, AyahEntity>{};

    for (final sNode in doc.findAllElements('sura')) {
      final sNum = int.parse(sNode.getAttribute('index')!);
      final sName = sNode.getAttribute('name')!;

      if (sNum < 1 || sNum > 114) {
        throw FormatException('رقم سورة غير صحيح: $sNum');
      }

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

      surahs.add(
        SurahEntity(
          number: sNum,
          name: sName,
          isMeccan: meta['m'] as bool,
          startPage: meta['p'] as int,
          ayahs: ayahs,
        ),
      );
    }

    if (surahs.length != 114) {
      throw FormatException(
        'بيانات القرآن غير مكتملة: تم العثور على ${surahs.length} سورة فقط.',
      );
    }

    _cache = surahs;
    _ayahMap = map;

    return surahs;
  }

  Future> loadPageData(int pageNumber) async {
    if (pageNumber < 1 || pageNumber > 604) {
      throw RangeError.range(pageNumber, 1, 604, 'pageNumber');
    }

    await loadAllSurahs();

    final pad = pageNumber.toString().padLeft(3, '0');

    try {
      String raw;

      // 1. المحاولة أولًا من حزمة المصحف المثبّتة في التخزين الداخلي
      final installedFile =
          await _packageManager.getInstalledPageFile(pageNumber);

      if (installedFile != null) {
        raw = await installedFile.readAsString();
      } else {
        // 2. الرجوع إلى الأصول المضمّنة في التطبيق إن وُجدت
        raw = await rootBundle.loadString(
          'assets/mushaf/pages/page-$pad.json',
        );
      }

      final decoded = json.decode(raw);

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('تنسيق بيانات الصفحة غير صحيح.');
      }

      if (_ayahMap == null) {
        throw StateError('لم يتم تحميل خريطة الآيات.');
      }

      return {
        'layout': decoded,
        'ayahMap': _ayahMap!,
      };
    } catch (e) {
      throw Exception('تعذر تحميل صفحة المصحف رقم $pageNumber: $e');
    }
  }
}
