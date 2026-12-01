import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class BookmarkItem {
  final int page;
  final String surah;
  final int ayah;
  final String note;
  final String date;

  const BookmarkItem({
    required this.page,
    required this.surah,
    required this.ayah,
    required this.note,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'page': page,
        'surah': surah,
        'ayah': ayah,
        'note': note,
        'date': date,
      };

  factory BookmarkItem.fromJson(Map<String, dynamic> map) {
    return BookmarkItem(
      page: (map['page'] as num?)?.toInt() ?? 1,
      surah: map['surah']?.toString() ?? '',
      ayah: (map['ayah'] as num?)?.toInt() ?? 1,
      note: map['note']?.toString() ?? '',
      date: map['date']?.toString() ?? '',
    );
  }
}

class BookmarksRepository {
  static const String _storageKey = 'bookmarks';

  Future<List<BookmarkItem>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? [];
    final items = <BookmarkItem>[];

    for (final entry in raw) {
      try {
        final decoded = json.decode(entry);
        if (decoded is Map<String, dynamic>) {
          items.add(BookmarkItem.fromJson(decoded));
        } else if (decoded is Map) {
          items.add(BookmarkItem.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {}
    }

    return items;
  }

  Future<void> saveAll(List<BookmarkItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((e) => json.encode(e.toJson())).toList();
    await prefs.setStringList(_storageKey, encoded);
  }

  Future<bool> isPageBookmarked(int page) async {
    final items = await getAll();
    return items.any((item) => item.page == page);
  }

  /// يضيف العلامة إذا لم تكن موجودة، ويزيلها إذا كانت موجودة، ويعيد الحالة الجديدة (true = محفوظة)
  Future<bool> togglePageBookmark({
    required int page,
    required String surah,
    required int ayah,
  }) async {
    final items = await getAll();
    final existingIndex = items.indexWhere((item) => item.page == page);

    if (existingIndex != -1) {
      items.removeAt(existingIndex);
      await saveAll(items);
      return false;
    } else {
      items.insert(
        0,
        BookmarkItem(
          page: page,
          surah: surah,
          ayah: ayah,
          note: 'سورة $surah • آية $ayah',
          date: DateTime.now().toString().substring(0, 16),
        ),
      );
      await saveAll(items);
      return true;
    }
  }

  Future<void> removePage(int page) async {
    final items = await getAll();
    items.removeWhere((item) => item.page == page);
    await saveAll(items);
  }

  Future<void> updateNote(int page, String newNote) async {
    final items = await getAll();
    final index = items.indexWhere((item) => item.page == page);
    if (index != -1) {
      final old = items[index];
      items[index] = BookmarkItem(
        page: old.page,
        surah: old.surah,
        ayah: old.ayah,
        note: newNote,
        date: old.date,
      );
      await saveAll(items);
    }
  }
}
