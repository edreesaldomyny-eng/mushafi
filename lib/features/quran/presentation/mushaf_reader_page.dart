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

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
    _pageController = PageController(initialPage: _currentPage - 1);
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _fontScale = p.getDouble('fontScale') ?? 1.0);
    });
  }

  Future<void> _saveLastPosition(int page, String surahName) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('lastPage', page);
    if (surahName.isNotEmpty) await p.setString('lastSurah', surahName);
  }

  Future<void> _addBookmark(String surahName, int ayahNum) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList('bookmarks') ?? [];
    list.add(json.encode({
      'page': _currentPage,
      'surah': surahName,
      'ayah': ayahNum,
      'note': 'صفحة $_currentPage',
      'date': DateTime.now().toString().substring(0, 16),
    }));
    await p.setStringList('bookmarks', list);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ علامة مرجعية: سورة $surahName • صفحة $_currentPage')),
      );
    }
  }

  void _openNavigationSheet() {
    final pageCtrl = TextEditingController(text: '$_currentPage');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 18, right: 18, top: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('الانتقال السريع في مصحف المدينة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: pageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'رقم الصفحة (1 - 604)', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    final target = (int.tryParse(pageCtrl.text) ?? _currentPage).clamp(1, 604);
                    Navigator.pop(ctx);
                    _pageController.jumpToPage(target - 1);
                  },
                  child: const Text('انتقال'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text('الجزء (1 - 30):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 30,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    label: Text('الجزء ${i + 1}'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pageController.jumpToPage(kJuzPages[i] - 1);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text('الحزب (1 - 60):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 60,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    label: Text('الحزب ${i + 1}'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pageController.jumpToPage(((i * 604) ~/ 60).clamp(0, 603));
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text('الربع (1 - 240):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 240,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    label: Text('الربع ${i + 1}'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pageController.jumpToPage(((i * 604) ~/ 240).clamp(0, 603));
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _toArabicNum(int n) {
    const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  @override
  Widget build(BuildContext context) {
    final juz = ((_currentPage - 1) ~/ 20) + 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text('صفحة $_currentPage  •  الجزء ${juz.clamp(1, 30)}'),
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
        onPageChanged: (idx) {
          setState(() => _currentPage = idx + 1);
        },
        itemBuilder: (ctx, index) {
          final pageNum = index + 1;
          return FutureBuilder(
            future: widget.repository.loadPageData(pageNum),
            builder: (ctx, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final layout = snap.data!['layout'] as Map;
              final ayahMap = snap.data!['ayahMap'] as Map;
              final lines = (layout['lines'] as List?) ?? [];

              final lineWidgets = <Widget>[];
              final pageAyahs = <AyahEntity>[];
              String activeSurah = '';

              for (final line in lines) {
                final type = line['line_type'] ?? 'ayah';
                if (type == 'surah_name') {
                  final sn = line['surah_number'] ?? 1;
                  final sObj = widget.surahs.firstWhere((s) => s.number == sn, orElse: () => widget.surahs[0]);
                  if (activeSurah.isEmpty) activeSurah = sObj.name;
                  lineWidgets.add(
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D4F3C).withOpacity(0.12),
                        border: Border.all(color: const Color(0xFFC9A227), width: 1.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'سُورَةُ ${sObj.name}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? const Color(0xFFC9A227) : const Color(0xFF0D4F3C),
                        ),
                      ),
                    ),
                  );
                } else if (type == 'basmallah') {
                  lineWidgets.add(
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'UthmaniFont', fontSize: 18),
                      ),
                    ),
                  );
                } else {
                  final words = (line['words'] as List?) ?? [];
                  final lineKeys = <String>[];
                  final rawTokens = <String>[];

                  for (final w in words) {
                    final txt = (w['text'] ?? '').toString().trim();
                    if (txt.isNotEmpty) rawTokens.add(txt);
                    final loc = (w['location'] ?? '').toString().split(':');
                    if (loc.length >= 2) {
                      final key = '${loc[0]}:${loc[1]}';
                      if (!lineKeys.contains(key)) lineKeys.add(key);
                      final ayahObj = ayahMap[key];
                      if (ayahObj is AyahEntity) {
                        if (activeSurah.isEmpty) activeSurah = ayahObj.surahName;
                        if (!pageAyahs.any((a) => a.surahNumber == ayahObj.surahNumber && a.ayahNumber == ayahObj.ayahNumber)) {
                          pageAyahs.add(ayahObj);
                        }
                      }
                    }
                  }

                  final displayLine = rawTokens.isNotEmpty
                      ? rawTokens.join(' ')
                      : lineKeys.map((k) {
                          final a = ayahMap[k];
                          return a is AyahEntity ? '${a.text} ﴿${_toArabicNum(a.ayahNumber)}﴾' : '';
                        }).where((s) => s.isNotEmpty).join(' ');

                  if (displayLine.isNotEmpty) {
                    lineWidgets.add(
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            displayLine,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'UthmaniFont',
                              fontSize: 21 * _fontScale,
                              height: 1.65,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                }
              }

              if (activeSurah.isNotEmpty) {
                _saveLastPosition(pageNum, activeSurah);
              }

              return Container(
                margin: const EdgeInsets.all(10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF16221E) : const Color(0xFFFFFDF7),
                  border: Border.all(color: const Color(0xFFC9A227), width: 2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(activeSurah, style: const TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFFC9A227))),
                        const Text('مصحف المدينة • 15 سطراً', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                    const Divider(color: Color(0xFFC9A227), thickness: 0.8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: lineWidgets,
                        ),
                      ),
                    ),
                    const Divider(color: Color(0xFFC9A227), thickness: 0.8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.bookmark_add_outlined),
                          tooltip: 'إضافة علامة مرجعية',
                          onPressed: () => _addBookmark(activeSurah, pageAyahs.isNotEmpty ? pageAyahs.first.ayahNumber : 1),
                        ),
                        Text('﴿ ${_toArabicNum(pageNum)} ﴾', style: const TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold, fontSize: 17)),
                        IconButton(
                          icon: const Icon(Icons.share_outlined),
                          tooltip: 'نسخ أو مشاركة آيات الصفحة',
                          onPressed: () {
                            final textToShare = pageAyahs.map((a) => '${a.text} (${a.surahName}: ${a.ayahNumber})').join('\n');
                            showModalBottomSheet(
                              context: context,
                              builder: (c) => SafeArea(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.copy),
                                      title: const Text('نسخ آيات الصفحة'),
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: textToShare));
                                        Navigator.pop(c);
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الآيات')));
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.share),
                                      title: const Text('مشاركة الآيات'),
                                      onTap: () {
                                        Navigator.pop(c);
                                        Share.share(textToShare);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
