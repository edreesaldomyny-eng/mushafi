import 'package:flutter/material.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/mushaf_reader_page.dart';
import '../data/bookmarks_repository.dart';

class BookmarksPage extends StatefulWidget {
  final QuranRepository repository;
  final List<SurahEntity> surahs;

  const BookmarksPage({
    super.key,
    required this.repository,
    required this.surahs,
  });

  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  final BookmarksRepository _bookmarksRepo = BookmarksRepository();
  List<BookmarkItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await _bookmarksRepo.getAll();
    if (!mounted) return;
    setState(() {
      _items = loaded;
      _loading = false;
    });
  }

  void _editNote(BookmarkItem item) {
    final ctrl = TextEditingController(text: item.note);
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل ملاحظة العلامة'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'الملاحظة',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _bookmarksRepo.updateNote(item.page, ctrl.text.trim());
              if (c.mounted) Navigator.pop(c);
              await _load();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmark_border_rounded,
                size: 64,
                color: const Color(0xFFC9A227).withOpacity(0.7),
              ),
              const SizedBox(height: 16),
              const Text(
                'لا توجد علامات مرجعية محفوظة بعد',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'يمكنك إضافة علامة أو إزالتها مباشرة من شريط الأدوات أسفل أي صفحة في المصحف.',
                style: TextStyle(color: Colors.grey, height: 1.6),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final b = _items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: const Color(0xFFC9A227).withOpacity(0.35),
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF0D4F3C).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.bookmark,
                color: Color(0xFFC9A227),
                size: 26,
              ),
            ),
            title: Text(
              'سورة ${b.surah} • صفحة ${b.page}',
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              '${b.note}\n${b.date}',
              style: const TextStyle(height: 1.5),
            ),
            isThreeLine: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'تعديل الملاحظة',
                  onPressed: () => _editNote(b),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: 'حذف العلامة',
                  onPressed: () async {
                    await _bookmarksRepo.removePage(b.page);
                    await _load();
                  },
                ),
              ],
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MushafReaderPage(
                    initialPage: b.page,
                    repository: widget.repository,
                    surahs: widget.surahs,
                  ),
                ),
              );
              await _load();
            },
          ),
        );
      },
    );
  }
}
