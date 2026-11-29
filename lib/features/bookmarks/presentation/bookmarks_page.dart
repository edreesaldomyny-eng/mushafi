import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/mushaf_reader_page.dart';

class BookmarksPage extends StatefulWidget {
  final QuranRepository repository;
  final List<SurahEntity> surahs;
  const BookmarksPage({super.key, required this.repository, required this.surahs});
  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  List _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList('bookmarks') ?? [];
    if (mounted) setState(() => _items = raw.map((e) => json.decode(e)).toList());
  }

  Future<void> _saveAll() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('bookmarks', _items.map((e) => json.encode(e)).toList());
  }

  void _editNote(int index) {
    final ctrl = TextEditingController(text: _items[index]['note'] ?? '');
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل ملاحظة العلامة'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'الملاحظة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              setState(() => _items[index]['note'] = ctrl.text.trim());
              await _saveAll();
              if (c.mounted) Navigator.pop(c);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Center(child: Text('لا توجد علامات مرجعية محفوظة بعد.\nيمكنك إضافتها من داخل صفحات المصحف.', textAlign: TextAlign.center));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final b = _items[i] as Map;
        return Card(
          child: ListTile(
            leading: const Icon(Icons.bookmark, color: Color(0xFFC9A227), size: 30),
            title: Text('سورة ${b['surah'] ?? ''} • صفحة ${b['page']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${b['note'] ?? ''}\n${b['date'] ?? ''}'),
            isThreeLine: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _editNote(i)),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    setState(() => _items.removeAt(i));
                    await _saveAll();
                  },
                ),
              ],
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MushafReaderPage(
                  initialPage: b['page'] ?? 1,
                  repository: widget.repository,
                  surahs: widget.surahs,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
