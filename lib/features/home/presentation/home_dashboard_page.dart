import 'package:flutter/material.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_entities.dart';
import '../../quran/presentation/mushaf_reader_page.dart';

class HomeDashboardPage extends StatelessWidget {
  final int lastPage;
  final String lastSurah;
  final QuranRepository repository;
  final List<SurahEntity> surahs;
  final Function(int) onSwitchTab;
  final VoidCallback onRefresh;

  const HomeDashboardPage({
    super.key,
    required this.lastPage,
    required this.lastSurah,
    required this.repository,
    required this.surahs,
    required this.onSwitchTab,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF0D4F3C), Color(0xFF166B52)]),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFC9A227), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ', style: TextStyle(fontFamily: 'UthmaniFont', color: Color(0xFFC9A227), fontSize: 18)),
              const SizedBox(height: 8),
              const Text('مُصحفي — مصحف المدينة النبوية', style: TextStyle(fontFamily: 'Amiri', color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('رواية حفص عن عاصم • 604 صفحات • 15 سطراً', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const Divider(color: Colors.white24, height: 22),
              Text('آخر موضع قراءة: سورة $lastSurah • صفحة $lastPage', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC9A227), foregroundColor: Colors.black),
                icon: const Icon(Icons.menu_book),
                label: const Text('متابعة القراءة من حيث توقفت', style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: surahs.isEmpty
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MushafReaderPage(
                              initialPage: lastPage,
                              repository: repository,
                              surahs: surahs,
                            ),
                          ),
                        );
                        onRefresh();
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('الوصول السريع', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            _NavCard(icon: Icons.auto_stories, title: 'فهرس السور (114)', onTap: () => onSwitchTab(1)),
            _NavCard(icon: Icons.bookmarks, title: 'العلامات المرجعية', onTap: () => onSwitchTab(2)),
            _NavCard(icon: Icons.headphones, title: 'التلاوة الصوتية', onTap: () => onSwitchTab(3)),
            _NavCard(icon: Icons.settings, title: 'الإعدادات والنسخ', onTap: () => onSwitchTab(4)),
          ],
        ),
      ],
    );
  }
}

class _NavCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _NavCard({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: const Color(0xFF0D4F3C)),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
