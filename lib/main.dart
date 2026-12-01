import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'features/audio/presentation/audio_page.dart';
import 'features/bookmarks/presentation/bookmarks_page.dart';
import 'features/home/presentation/home_dashboard_page.dart';
import 'features/quran/data/mushaf_package_manager.dart';
import 'features/quran/data/quran_repository.dart';
import 'features/quran/domain/quran_entities.dart';
import 'features/quran/presentation/mushaf_setup_page.dart';
import 'features/quran/presentation/surah_index_page.dart';
import 'features/settings/presentation/settings_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MushafiApp()));
}

class MushafiApp extends StatefulWidget {
  const MushafiApp({super.key});

  @override
  State<MushafiApp> createState() => _MushafiAppState();
}

class _MushafiAppState extends State<MushafiApp> {
  final MushafPackageManager _packageManager = MushafPackageManager();
  bool _isDark = false;
  bool? _resourcesReady;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    final prefs = await SharedPreferences.getInstance();
    final isInstalled = await _packageManager.isInstalled();
    final hasBundled = await _packageManager.hasBundledAssets();

    if (!mounted) return;
    setState(() {
      _isDark = prefs.getBool('isDark') ?? false;
      _resourcesReady = isInstalled || hasBundled;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مصحفي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'SA'),
      supportedLocales: const [Locale('ar', 'SA')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: _resourcesReady == null
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : !_resourcesReady!
              ? MushafSetupPage(
                  onInstalled: () {
                    setState(() => _resourcesReady = true);
                  },
                )
              : MainShell(
                  isDark: _isDark,
                  onDarkChanged: (v) async {
                    final p = await SharedPreferences.getInstance();
                    await p.setBool('isDark', v);
                    setState(() => _isDark = v);
                  },
                ),
    );
  }
}

class MainShell extends StatefulWidget {
  final bool isDark;
  final ValueChanged<bool> onDarkChanged;

  const MainShell({
    super.key,
    required this.isDark,
    required this.onDarkChanged,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final QuranRepository _repo = QuranRepository();
  List<SurahEntity> _surahs = [];
  int _tabIndex = 0;
  int _lastPage = 1;
  String _lastSurah = 'الفاتحة';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final list = await _repo.loadAllSurahs();
    await _refreshState();
    if (mounted) setState(() => _surahs = list);
  }

  Future<void> _refreshState() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _lastPage = p.getInt('lastPage') ?? 1;
      _lastSurah = p.getString('lastSurah') ?? 'الفاتحة';
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeDashboardPage(
        lastPage: _lastPage,
        lastSurah: _lastSurah,
        repository: _repo,
        surahs: _surahs,
        onSwitchTab: (i) => setState(() => _tabIndex = i),
        onRefresh: _refreshState,
      ),
      SurahIndexPage(
        repository: _repo,
        surahs: _surahs,
        onReturn: _refreshState,
      ),
      BookmarksPage(repository: _repo, surahs: _surahs),
      AudioPage(surahs: _surahs),
      SettingsPage(
        isDark: widget.isDark,
        onDarkChanged: widget.onDarkChanged,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('مُصحفي')),
      body: Column(
        children: [
          Expanded(
            child: _surahs.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : screens[_tabIndex],
          ),
          MiniAudioPlayerBar(
            onTapOpenAudio: () => setState(() => _tabIndex = 3),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) {
          setState(() => _tabIndex = i);
          _refreshState();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'المصحف',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border),
            selectedIcon: Icon(Icons.bookmark),
            label: 'العلامات',
          ),
          NavigationDestination(
            icon: Icon(Icons.headphones_outlined),
            selectedIcon: Icon(Icons.headphones),
            label: 'التلاوة',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}
