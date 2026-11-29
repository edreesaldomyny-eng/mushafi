class AyahEntity {
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String text;
  const AyahEntity({required this.surahNumber, required this.surahName, required this.ayahNumber, required this.text});
}

class SurahEntity {
  final int number;
  final String name;
  final bool isMeccan;
  final int startPage;
  final List<AyahEntity> ayahs;
  const SurahEntity({required this.number, required this.name, required this.isMeccan, required this.startPage, required this.ayahs});
}
