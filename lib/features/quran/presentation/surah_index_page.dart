import 'package:flutter/material.dart';
import '../data/quran_repository.dart';
import '../domain/quran_entities.dart';
import 'mushaf_reader_page.dart';

class SurahIndexPage extends StatefulWidget {
  final QuranRepository repository;
  final List<SurahEntity> surahs;
  final VoidCallback onReturn;
  const SurahIndexPage({super.key, required this.repository, required this.surahs, required this.onReturn});
  @override
  State<SurahIndexPage> createState() => _SurahIndexPageState();
}

class _SurahIndexPageState extends State<SurahIndexPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.surahs.where((s) => s.name.contains(_query) || s.number.toString() == _query).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (ctx, i) {
              final s = filtered[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF0D4F3C),
                  foregroundColor: const Color(0xFFC9A227),
                  child: Text('${s.number}'),
                ),
                title: Text('سورة ${s.name}', style: const TextStyle(fontFamily: 'Amiri', fontSize: 19, fontWeight: FontWeight.bold)),
                subtitle: Text('${s.isMeccan ? 'مكية' : 'مدنية'}  •  ${s.ayahs.length} آية  •  صفحة ${s.startPage}'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MushafReaderPage(
                        initialPage: s.startPage,
                        repository: widget.repository,
                        surahs: widget.surahs,
                      ),
                    ),
                  );
                  widget.onReturn();
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
