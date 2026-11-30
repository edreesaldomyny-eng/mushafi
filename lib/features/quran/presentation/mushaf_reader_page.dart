import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran_repository.dart';
import '../domain/quran_entities.dart';

const List<int> kJuzPages = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182,
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582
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

  late int _currentPage;

  double _fontScale = 1.0;

  static final Map<String, Future<void>> _fontCache = {};
final Map<int, Future<List<dynamic>>> _pageLoadCache = {};
  int _lastSavedPage = -1;

  @override
  void initState() {
    super.initState();

    _currentPage = widget.initialPage.clamp(1, 604);

    _pageController = PageController(
      initialPage: _currentPage - 1,
    );

    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _fontScale = prefs.getDouble('fontScale') ?? 1.0;
    });
  }

  Future<void> _saveLastPosition(
    int page,
    String surahName,
  ) async {
    if (_lastSavedPage == page) return;

    _lastSavedPage = page;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt('lastPage', page);

    if (surahName.isNotEmpty) {
      await prefs.setString('lastSurah', surahName);
    }
  }

  Future<void> _addBookmark(
    String surahName,
    int ayahNum,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final list = prefs.getStringList('bookmarks') ?? [];

    list.add(
      json.encode({
        'page': _currentPage,
        'surah': surahName,
        'ayah': ayahNum,
        'note': 'صفحة $_currentPage',
        'date': DateTime.now().toString().substring(0, 16),
      }),
    );

    await prefs.setStringList('bookmarks', list);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم حفظ علامة مرجعية: سورة $surahName • صفحة $_currentPage',
        ),
      ),
    );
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
          rootBundle.load(
            'assets/mushaf/fonts/QCF2$number.ttf',
          ),
        );

        await loader.load();
      },
    );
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
  static Future<void>? _specialFontFuture;

  Future<void> _loadSpecialFont() {
    return _specialFontFuture ??= () async {
      final loader = FontLoader('QCF2Special');

      loader.addFont(
        rootBundle.load(
          'assets/mushaf/fonts/QCF2BSML.ttf',
        ),
      );

      await loader.load();
    }();
  }

  String _toArabicNum(int number) {
    const digits = [
      '٠', '١', '٢', '٣', '٤',
      '٥', '٦', '٧', '٨', '٩'
    ];

    return number
        .toString()
        .split('')
        .map((c) => digits[int.parse(c)])
        .join();
  }

  void _openNavigationSheet() {
    final pageController = TextEditingController(
      text: '$_currentPage',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 18,
            right: 18,
            top: 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'الانتقال السريع في مصحف المدينة',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: pageController,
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
                      final target = (
                        int.tryParse(pageController.text) ??
                        _currentPage
                      ).clamp(1, 604);

                      Navigator.pop(ctx);

                      _pageController.jumpToPage(target - 1);
                    },
                    child: const Text('انتقال'),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              const Text(
                'الجزء (1 - 30)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              SizedBox(
                height: 45,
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

                          _pageController.jumpToPage(
                            kJuzPages[i] - 1,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'الحزب (1 - 60)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              SizedBox(
                height: 45,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 60,
                  itemBuilder: (_, i) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ActionChip(
                        label: Text('الحزب ${i + 1}'),
                        onPressed: () {
                          Navigator.pop(ctx);

                          _pageController.jumpToPage(
                            ((i * 604) ~/ 60).clamp(0, 603),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  SurahEntity? _findSurah(int number) {
    for (final surah in widget.surahs) {
      if (surah.number == number) {
        return surah;
      }
    }

    return null;
  }

  Widget _buildQuranLine(
    Map line,
    int pageNumber,
    bool isDark,
  ) {
    final type = line['type']?.toString() ?? 'blank';

    if (type == 'blank') {
      return const SizedBox.expand();
    }

    if (type == 'surah_name') {
      final decor = line['decor'] as Map? ?? {};

      final surahNumber = decor['surah'] as int? ?? 1;

      final surah = _findSurah(surahNumber);

      return Center(
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(
            vertical: 2,
            horizontal: 5,
          ),
          padding: const EdgeInsets.symmetric(
            vertical: 3,
            horizontal: 8,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0D4F3C).withOpacity(0.10),
            border: Border.all(
              color: const Color(0xFFC9A227),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(7),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'سُورَةُ ${surah?.name ?? ''}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontWeight: FontWeight.bold,
                fontSize: 19,
                color: isDark
                    ? const Color(0xFFC9A227)
                    : const Color(0xFF0D4F3C),
              ),
            ),
          ),
        ),
      );
    }

    if (type == 'basmallah') {
      final decor = line['decor'] as Map? ?? {};

      final glyph = decor['glyph']?.toString() ?? '﷽';

      return Center(
        child: Text(
          glyph,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'QCF2Special',
            fontSize: 24,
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
        return const SizedBox.expand();
      }

      final text = qpcWords.join(' ');
      final centered = line['centered'] == true;

      return SizedBox(
        width: double.infinity,
        child: Center(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                textAlign: centered
                    ? TextAlign.center
                    : TextAlign.start,
                style: TextStyle(
                  fontFamily: _pageFontFamily(pageNumber),
                  fontSize: 22 * _fontScale,
                  height: 1.0,
                  color: isDark
                      ? const Color(0xFFF5EEDB)
                      : const Color(0xFF201D18),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return const SizedBox.expand();
  }

  Widget _buildPage(
    int pageNumber,
    Map data,
    bool isDark,
  ) {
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

    if (activeSurah.isNotEmpty) {
      _saveLastPosition(pageNumber, activeSurah);
    }

    final displayLines = List<Widget>.generate(
      15,
      (index) {
        final line = index < lines.length
            ? lines[index] as Map
            : <String, dynamic>{'type': 'blank'};

        return Expanded(
          child: SizedBox(
            width: double.infinity,
            child: _buildQuranLine(
              line,
              pageNumber,
              isDark,
            ),
          ),
        );
      },
    );

    return Container(
      margin: const EdgeInsets.all(9),
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16221E)
            : const Color(0xFFFFFDF7),
        border: Border.all(
          color: const Color(0xFFC9A227),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  activeSurah,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFFC9A227),
                  ),
                ),
              ),

              const Text(
                'مصحف المدينة',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                ),
              ),
            ],
          ),

          const Divider(
            color: Color(0xFFC9A227),
            thickness: 0.8,
          ),

          Expanded(
            child: Column(
              children: displayLines,
            ),
          ),

          const Divider(
            color: Color(0xFFC9A227),
            thickness: 0.8,
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.bookmark_add_outlined),
                tooltip: 'إضافة علامة مرجعية',
                onPressed: () {
                  _addBookmark(
                    activeSurah,
                    pageAyahs.isNotEmpty
                        ? pageAyahs.first.ayahNumber
                        : 1,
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
                        (a) =>
                            '${a.text} (${a.surahName}: ${a.ayahNumber})',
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

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final juz = ((_currentPage - 1) ~/ 20) + 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'صفحة $_currentPage • الجزء ${juz.clamp(1, 30)}',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.explore_outlined),
            tooltip: 'الانتقال إلى',
            onPressed: _openNavigationSheet,
          ),
        ],
      ),

      body: PageView.builder(
        controller: _pageController,
        itemCount: 604,

        onPageChanged: (index) {
          setState(() {
            _currentPage = index + 1;
          });
        },

        itemBuilder: (context, index) {
          final pageNumber = index + 1;

          return FutureBuilder<List<dynamic>>(
  future: _loadPageBundle(pageNumber),

  builder: (context, snapshot) {
    if (snapshot.hasError) {
      return Center(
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
      );
    }

    if (!snapshot.hasData) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final data = snapshot.data![0] as Map;

    return _buildPage(
      pageNumber,
      data,
      isDark,
    );
  },
);
        },
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}
