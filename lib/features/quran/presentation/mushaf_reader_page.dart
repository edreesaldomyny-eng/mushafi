import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran_repository.dart';
import '../domain/quran_entities.dart';

/// بدايات الأجزاء الثلاثين في مصحف المدينة النبوية (604 صفحات)
const List<int> kJuzStartPages = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182,
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
];

/// بدايات أرباع الأحزاب الـ 240 في مصحف المدينة النبوية
const List<int> kHizbQuarterStartPages = [
  1, 5, 7, 9, 11, 14, 17, 19,
  22, 24, 27, 29, 32, 34, 37, 39,
  42, 44, 46, 49, 51, 54, 56, 59,
  62, 64, 67, 69, 72, 74, 77, 79,
  82, 84, 87, 89, 92, 94, 97, 99,
  102, 104, 106, 109, 111, 114, 116, 119,
  121, 124, 126, 129, 132, 134, 137, 139,
  142, 144, 146, 149, 151, 154, 156, 159,
  162, 164, 167, 169, 172, 174, 177, 179,
  182, 184, 187, 189, 192, 194, 197, 199,
  201, 204, 206, 209, 212, 214, 217, 219,
  222, 224, 226, 229, 231, 234, 236, 239,
  242, 244, 247, 249, 252, 254, 257, 259,
  262, 264, 267, 269, 272, 274, 277, 279,
  282, 284, 287, 289, 292, 294, 297, 299,
  302, 304, 307, 309, 312, 314, 317, 319,
  322, 324, 327, 329, 332, 334, 337, 339,
  342, 344, 347, 349, 352, 354, 357, 359,
  362, 364, 367, 369, 371, 374, 377, 379,
  382, 384, 386, 389, 392, 394, 397, 399,
  402, 404, 407, 409, 411, 414, 416, 419,
  422, 424, 426, 429, 431, 434, 436, 439,
  442, 444, 446, 449, 451, 453, 456, 459,
  462, 464, 467, 469, 472, 474, 477, 479,
  482, 484, 486, 489, 491, 494, 496, 499,
  502, 504, 507, 509, 511, 514, 516, 519,
  522, 524, 526, 529, 531, 534, 536, 539,
  542, 544, 546, 549, 551, 553, 556, 558,
  562, 564, 566, 568, 570, 572, 575, 578,
  582, 585, 587, 590, 592, 595, 598, 601,
];

class MushafReaderPage extends StatefulWidget {
  final int initialPage;
  final QuranRepository repository;
  final List<SurahEntity> surahs;

  const MushafReaderPage({
    super.key,
    required this.initialPage,
    required this.repository,
    required this.surahs,
  });

  @override
  State<MushafReaderPage> createState() => _MushafReaderPageState();
}

class _MushafReaderPageState extends State<MushafReaderPage> {
  late PageController _pageController;
  ScrollController? _scrollController;

  late int _currentPage;
  double _fontScale = 1.0;
  bool _isContinuousMode = false;
  Set<int> _bookmarkedPages = {};

  static final Map<String, Future<void>> _fontCache = {};
  final Map<int, Future<List<dynamic>>> _pageLoadCache = {};
  int _lastSavedPage = -1;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
    _pageController = PageController(initialPage: _currentPage - 1);
    _loadSettingsAndBookmarks();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _scrollController?.dispose();
    super.dispose();
  }

  Future<void> _loadSettingsAndBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final rawBookmarks = prefs.getStringList('bookmarks') ?? [];
    final pages = <int>{};
    for (final item in rawBookmarks) {
      try {
        final decoded = json.decode(item);
        if (decoded is Map && decoded['page'] is int) {
          pages.add(decoded['page'] as int);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _fontScale = prefs.getDouble('fontScale') ?? 1.0;
      _isContinuousMode = prefs.getBool('continuousMode') ?? false;
      _bookmarkedPages = pages;
    });
  }

  Future<void> _toggleReadingMode() async {
    final nextMode = !_isContinuousMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('continuousMode', nextMode);

    if (!mounted) return;
    setState(() {
      _isContinuousMode = nextMode;
      if (!_isContinuousMode) {
        _pageController.dispose();
        _pageController = PageController(initialPage: _currentPage - 1);
      } else {
        _scrollController?.dispose();
        _scrollController = ScrollController();
      }
    });
  }

  Future<void> _saveLastPosition(int page, String surahName) async {
    if (_lastSavedPage == page) return;
    _lastSavedPage = page;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lastPage', page);
    if (surahName.isNotEmpty) {
      await prefs.setString('lastSurah', surahName);
    }
  }

  Future<void> _toggleBookmark(
    int pageNumber,
    String surahName,
    int ayahNum,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('bookmarks') ?? [];
    final exists = _bookmarkedPages.contains(pageNumber);

    if (exists) {
      list.removeWhere((item) {
        try {
          final decoded = json.decode(item);
          return decoded is Map && decoded['page'] == pageNumber;
        } catch (_) {
          return false;
        }
      });
      await prefs.setStringList('bookmarks', list);
      if (!mounted) return;
      setState(() => _bookmarkedPages.remove(pageNumber));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تمت إزالة العلامة المرجعية من صفحة $pageNumber'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      list.add(
        json.encode({
          'page': pageNumber,
          'surah': surahName,
          'ayah': ayahNum,
          'note': 'سورة $surahName • آية $ayahNum',
          'date': DateTime.now().toString().substring(0, 16),
        }),
      );
      await prefs.setStringList('bookmarks', list);
      if (!mounted) return;
      setState(() => _bookmarkedPages.add(pageNumber));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم حفظ علامة مرجعية: سورة $surahName • صفحة $pageNumber',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  String _pageFontFamily(int page) {
    final number = page.toString().padLeft(3, '0');
    return 'QCFPage$number';
  }

  Future<void> _loadPageFont(int page) {
    final number = page.toString().padLeft(3, '0');
    final family = _pageFontFamily(page);

    return _fontCache.putIfAbsent(
      family,
      () async {
        final loader = FontLoader(family);
        loader.addFont(
          rootBundle.load('assets/mushaf/fonts/QCF2$number.ttf'),
        );
        await loader.load();
      },
    );
  }

  static Future<void>? _specialFontFuture;

  Future<void> _loadSpecialFont() {
    return _specialFontFuture ??= () async {
      final loader = FontLoader('QCF2Special');
      loader.addFont(
        rootBundle.load('assets/mushaf/fonts/QCF2BSML.ttf'),
      );
      await loader.load();
    }();
  }

  Future<List<dynamic>> _loadPageBundle(int page) {
    return _pageLoadCache.putIfAbsent(page, () async {
      try {
        return await Future.wait<dynamic>([
          widget.repository.loadPageData(page),
          _loadPageFont(page),
          _loadSpecialFont(),
        ]);
      } catch (_) {
        _pageLoadCache.remove(page);
        rethrow;
      }
    });
  }

  int _juzForPage(int page) {
    int juz = 1;
    for (int i = 0; i < kJuzStartPages.length; i++) {
      if (page >= kJuzStartPages[i]) {
        juz = i + 1;
      } else {
        break;
      }
    }
    return juz;
  }

  int _quarterIndexForPage(int page) {
    int qIndex = 0;
    for (int i = 0; i < kHizbQuarterStartPages.length; i++) {
      if (page >= kHizbQuarterStartPages[i]) {
        qIndex = i;
      } else {
        break;
      }
    }
    return qIndex;
  }

  String _hizbQuarterLabel(int page) {
    final qIndex = _quarterIndexForPage(page);
    final hizb = (qIndex ~/ 4) + 1;
    final quarterInHizb = (qIndex % 4) + 1;
    const quarterNames = ['بداية الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع'];
    return 'الحزب $hizb (${quarterNames[quarterInHizb - 1]})';
  }

  String _toArabicNum(int number) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((c) => digits[int.parse(c)])
        .join();
  }

  void _jumpToPage(int targetPage) {
    final target = targetPage.clamp(1, 604);
    setState(() => _currentPage = target);
    if (!_isContinuousMode && _pageController.hasClients) {
      _pageController.jumpToPage(target - 1);
    }
  }

  void _openNavigationSheet() {
    final pageInput = TextEditingController(text: '$_currentPage');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 18,
            right: 18,
            top: 18,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'الانتقال السريع في مصحف المدينة',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: pageInput,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'رقم الصفحة (1 - 604)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () {
                        final target =
                            int.tryParse(pageInput.text) ?? _currentPage;
                        Navigator.pop(ctx);
                        _jumpToPage(target);
                      },
                      child: const Text('انتقال'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'الأجزاء (1 - 30)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 42,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: 30,
                    itemBuilder: (_, i) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ActionChip(
                          label: Text('الجزء ${i + 1}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _jumpToPage(kJuzStartPages[i]);
                          },
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'الأحزاب (1 - 60)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 42,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: 60,
                    itemBuilder: (_, i) {
                      final page = kHizbQuarterStartPages[i * 4];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ActionChip(
                          label: Text('الحزب ${i + 1}'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _jumpToPage(page);
                          },
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'أرباع الأحزاب (240 ربعًا)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 42,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: kHizbQuarterStartPages.length,
                    itemBuilder: (_, i) {
                      final hizb = (i ~/ 4) + 1;
                      final q = (i % 4) + 1;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ActionChip(
                          label: Text('ح$hizb • ر$q'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _jumpToPage(kHizbQuarterStartPages[i]);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  SurahEntity? _findSurah(int number) {
    for (final surah in widget.surahs) {
      if (surah.number == number) return surah;
    }
    return null;
  }

  /// يحسب حجم خط موحد لجميع أسطر الصفحة بناءً على أعرض سطر فيها
  double _computeUniformFontSize({
    required List<dynamic> lines,
    required String fontFamily,
    required double maxLineWidth,
    required double maxLineHeight,
  }) {
    const double probeSize = 24.0;
    double widestLineAtProbe = 0.0;

    for (final line in lines) {
      if (line is! Map || line['type'] != 'text') continue;
      final words = (line['words'] as List?) ?? [];
      final glyphs = <String>[];
      for (final w in words) {
        if (w is Map) {
          final g = w['qpcV2']?.toString() ?? '';
          if (g.isNotEmpty) glyphs.add(g);
        }
      }
      if (glyphs.isEmpty) continue;

      final painter = TextPainter(
        text: TextSpan(
          text: glyphs.join(' '),
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: probeSize,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.rtl,
        maxLines: 1,
      )..layout();

      if (painter.width > widestLineAtProbe) {
        widestLineAtProbe = painter.width;
      }
    }

    if (widestLineAtProbe <= 0) {
      return (20.0 * _fontScale).clamp(14.0, 32.0);
    }

    // هامش أمان بسيط (0.96) لمنع أي التفاف أو قص عند الحواف
    final widthFittedSize = (maxLineWidth * 0.96 / widestLineAtProbe) * probeSize;
    final heightFittedSize = maxLineHeight * 0.78;
    final baseSize = math.min(widthFittedSize, heightFittedSize);

    return (baseSize * _fontScale).clamp(13.0, 34.0);
  }

  Widget _buildQuranLine({
    required Map line,
    required int pageNumber,
    required bool isDark,
    required double uniformFontSize,
    required double lineHeight,
  }) {
    final type = line['type']?.toString() ?? 'blank';

    if (type == 'blank') {
      return SizedBox(height: lineHeight);
    }

    if (type == 'surah_name') {
      final decor = line['decor'] as Map? ?? {};
      final surahNumber = decor['surah'] as int? ?? 1;
      final surah = _findSurah(surahNumber);

      return SizedBox(
        height: lineHeight,
        child: Center(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [
                        const Color(0xFF0D4F3C).withOpacity(0.55),
                        const Color(0xFF166B52).withOpacity(0.35),
                      ]
                    : [
                        const Color(0xFF0D4F3C).withOpacity(0.12),
                        const Color(0xFFC9A227).withOpacity(0.14),
                      ],
              ),
              border: Border.all(
                color: const Color(0xFFC9A227),
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'سُورَةُ ${surah?.name ?? ''}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: isDark
                      ? const Color(0xFFE6C86E)
                      : const Color(0xFF0D4F3C),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (type == 'basmallah') {
      final decor = line['decor'] as Map? ?? {};
      final glyph = decor['glyph']?.toString() ?? '﷽';

      return SizedBox(
        height: lineHeight,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              glyph,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'QCF2Special',
                fontSize: uniformFontSize * 1.15,
                height: 1.0,
                color: isDark
                    ? const Color(0xFFF5EEDB)
                    : const Color(0xFF201D18),
              ),
            ),
          ),
        ),
      );
    }

    if (type == 'text') {
      final words = (line['words'] as List?) ?? [];
      final qpcWords = <String>[];

      for (final word in words) {
        if (word is! Map) continue;
        final glyph = word['qpcV2']?.toString() ?? '';
        if (glyph.isNotEmpty) {
          qpcWords.add(glyph);
        }
      }

      if (qpcWords.isEmpty) {
        return SizedBox(height: lineHeight);
      }

      final centered = line['centered'] == true;
      final textColor = isDark
          ? const Color(0xFFF5EEDB)
          : const Color(0xFF201D18);
      final textStyle = TextStyle(
        fontFamily: _pageFontFamily(pageNumber),
        fontSize: uniformFontSize,
        height: 1.0,
        color: textColor,
      );

      // الأسطر المتوسطة (مثل الفاتحة وأواخر السور) تُعرض متمركزة بنفس حجم خط الصفحة الموحد
      if (centered || qpcWords.length <= 2) {
        return SizedBox(
          height: lineHeight,
          width: double.infinity,
          child: Center(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                qpcWords.join(' '),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: textStyle,
              ),
            ),
          ),
        );
      }

      // الأسطر الممتدة تُوزع كلماتها بانتظام من اليمين إلى اليسار لمحاكاة محاذاة مصحف المدينة
      return SizedBox(
        height: lineHeight,
        width: double.infinity,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: qpcWords
                .map(
                  (glyph) => Text(
                    glyph,
                    maxLines: 1,
                    softWrap: false,
                    style: textStyle,
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    return SizedBox(height: lineHeight);
  }

  Widget _buildPage(
    int pageNumber,
    Map data,
    bool isDark, {
    double? fixedPageHeight,
  }) {
    final layout = data['layout'] as Map;
    final ayahMap = data['ayahMap'] as Map;
    final lines = (layout['lines'] as List?) ?? [];

    String activeSurah = '';
    final pageAyahs = <AyahEntity>[];

    for (final line in lines) {
      if (line is! Map) continue;
      final type = line['type']?.toString();

      if (type == 'surah_name') {
        final decor = line['decor'] as Map? ?? {};
        final number = decor['surah'] as int? ?? 1;
        activeSurah = _findSurah(number)?.name ?? activeSurah;
      }

      if (type != 'text') continue;
      final words = (line['words'] as List?) ?? [];

      for (final word in words) {
        if (word is! Map) continue;
        final location = word['location']?.toString() ?? '';
        final parts = location.split(':');
        if (parts.length < 2) continue;

        final key = '${parts[0]}:${parts[1]}';
        final ayah = ayahMap[key];

        if (ayah is AyahEntity) {
          if (activeSurah.isEmpty) {
            activeSurah = ayah.surahName;
          }
          final alreadyAdded = pageAyahs.any(
            (a) =>
                a.surahNumber == ayah.surahNumber &&
                a.ayahNumber == ayah.ayahNumber,
          );
          if (!alreadyAdded) {
            pageAyahs.add(ayah);
          }
        }
      }
    }

    if (activeSurah.isNotEmpty && pageNumber == _currentPage) {
      _saveLastPosition(pageNumber, activeSurah);
    }

    final isBookmarked = _bookmarkedPages.contains(pageNumber);

    return Container(
      height: fixedPageHeight,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF13201C) : const Color(0xFFFFFDF7),
        border: Border.all(
          color: const Color(0xFFC9A227),
          width: 1.8,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  activeSurah.isNotEmpty ? 'سورة $activeSurah' : '',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFFC9A227),
                  ),
                ),
              ),
              Text(
                'الجزء ${_juzForPage(pageNumber)} • ${_hizbQuarterLabel(pageNumber)}',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
            ],
          ),
          const Divider(
            color: Color(0xFFC9A227),
            thickness: 0.8,
            height: 10,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final lineHeight = constraints.maxHeight / 15.0;
                final uniformFontSize = _computeUniformFontSize(
                  lines: lines,
                  fontFamily: _pageFontFamily(pageNumber),
                  maxLineWidth: constraints.maxWidth,
                  maxLineHeight: lineHeight,
                );

                return Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List<Widget>.generate(15, (index) {
                    final line = index < lines.length
                        ? lines[index] as Map
                        : <String, dynamic>{'type': 'blank'};

                    return _buildQuranLine(
                      line: line,
                      pageNumber: pageNumber,
                      isDark: isDark,
                      uniformFontSize: uniformFontSize,
                      lineHeight: lineHeight,
                    );
                  }),
                );
              },
            ),
          ),
          const Divider(
            color: Color(0xFFC9A227),
            thickness: 0.8,
            height: 10,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: Icon(
                  isBookmarked
                      ? Icons.bookmark_remove
                      : Icons.bookmark_add_outlined,
                  color: isBookmarked ? const Color(0xFFC9A227) : null,
                ),
                tooltip: isBookmarked
                    ? 'إزالة العلامة المرجعية'
                    : 'إضافة علامة مرجعية',
                onPressed: () {
                  _toggleBookmark(
                    pageNumber,
                    activeSurah,
                    pageAyahs.isNotEmpty ? pageAyahs.first.ayahNumber : 1,
                  );
                },
              ),
              Text(
                '﴿ ${_toArabicNum(pageNumber)} ﴾',
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'نسخ أو مشاركة آيات الصفحة',
                onPressed: () {
                  final textToShare = pageAyahs
                      .map(
                        (a) => '${a.text} (${a.surahName}: ${a.ayahNumber})',
                      )
                      .join('\n');

                  showModalBottomSheet(
                    context: context,
                    builder: (ctx) {
                      return SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.copy),
                              title: const Text('نسخ آيات الصفحة'),
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: textToShare),
                                );
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ الآيات'),
                                  ),
                                );
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.share),
                              title: const Text('مشاركة الآيات'),
                              onTap: () {
                                Navigator.pop(ctx);
                                Share.share(textToShare);
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPageLoader(
    int pageNumber,
    bool isDark, {
    double? fixedPageHeight,
  }) {
    return FutureBuilder<List<dynamic>>(
      future: _loadPageBundle(pageNumber),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SizedBox(
            height: fixedPageHeight ?? 400,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'تعذر تحميل الصفحة $pageNumber',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _pageLoadCache.remove(pageNumber);
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return SizedBox(
            height: fixedPageHeight ?? 400,
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data![0] as Map;
        return _buildPage(
          pageNumber,
          data,
          isDark,
          fixedPageHeight: fixedPageHeight,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final juz = _juzForPage(_currentPage);

    return Scaffold(
      appBar: AppBar(
        title: Text('صفحة $_currentPage • الجزء $juz'),
        actions: [
          IconButton(
            icon: Icon(
              _isContinuousMode
                  ? Icons.auto_stories_outlined
                  : Icons.view_day_outlined,
            ),
            tooltip: _isContinuousMode
                ? 'التبديل إلى عرض الصفحة المفردة'
                : 'التبديل إلى العرض المستمر',
            onPressed: _toggleReadingMode,
          ),
          IconButton(
            icon: const Icon(Icons.explore_outlined),
            tooltip: 'الانتقال إلى',
            onPressed: _openNavigationSheet,
          ),
        ],
      ),
      body: _isContinuousMode
          ? LayoutBuilder(
              builder: (context, constraints) {
                final pageHeight = constraints.maxHeight;
                return ListView.builder(
                  controller: _scrollController,
                  itemCount: 604 - (_currentPage - 1),
                  itemBuilder: (context, index) {
                    final pageNumber = _currentPage + index;
                    return _buildPageLoader(
                      pageNumber,
                      isDark,
                      fixedPageHeight: pageHeight,
                    );
                  },
                );
              },
            )
          : Directionality(
              textDirection: TextDirection.rtl,
              child: PageView.builder(
                controller: _pageController,
                itemCount: 604,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index + 1;
                  });
                },
                itemBuilder: (context, index) {
                  final pageNumber = index + 1;
                  return _buildPageLoader(pageNumber, isDark);
                },
              ),
            ),
    );
  }
}
