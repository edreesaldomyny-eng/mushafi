import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'features/quran/data/quran_repository.dart';
import 'features/quran/data/mushaf_package_manager.dart';
import 'features/quran/domain/quran_entities.dart';
import 'features/quran/presentation/mushaf_setup_page.dart';
import 'features/quran/presentation/surah_index_page.dart';
import 'features/home/presentation/home_dashboard_page.dart';
import 'features/bookmarks/presentation/bookmarks_page.dart';
import 'features/audio/presentation/audio_page.dart';
import 'features/settings/presentation/settings_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MushafiApp());
}

class MushafiApp extends StatefulWidget {
  const MushafiApp({super.key});

  @override
  State<MushafiApp> createState() => _MushafiAppState();
}

class _MushafiAppState extends State<MushafiApp> {
  bool _isDark = false;
  bool _checking = true;
  bool _mushafInstalled = false;
  String? _startupError;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      final results = await Future.wait([
        SharedPreferences.getInstance(),
        MushafPackageManager().isInstalled(),
      ]);

      final preferences = results[0] as SharedPreferences;
      final installed = results[1] as bool;

      if (!mounted) return;

      setState(() {
        _isDark = preferences.getBool('isDark') ?? false;
        _mushafInstalled = installed;
        _checking = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _checking = false;
        _startupError = 'تعذر تهيئة التطبيق. يرجى إعادة المحاولة.';
      });
    }
  }

  Future<void> _onDarkChanged(bool value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('isDark', value);

    if (!mounted) return;

    setState(() {
      _isDark = value;
    });
  }

  void _onMushafInstalled() {
    if (!mounted) return;

    setState(() {
      _mushafInstalled = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget home;

    if (_checking) {
      home = const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    } else if (_startupError != null) {
      home = Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 16),
                Text(
                  _startupError!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _initializeApp,
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
      );
    } else if (!_mushafInstalled) {
      home = MushafSetupPage(
        onInstalled: _onMushafInstalled,
      );
    } else {
      home = MainShell(
        isDark: _isDark,
        onDarkChanged: _onDarkChanged,
      );
    }

    return MaterialApp(
      title: 'مصحفي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'SA'),
      supportedLocales: const [
        Locale('ar', 'SA'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: home,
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

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final list = await _repo.loadAllSurahs();

      final preferences = await SharedPreferences.getInstance();

      if (!mounted) return;

      setState(() {
        _surahs = list;
        _lastPage = preferences.getInt('lastPage') ?? 1;
        _lastSurah =
            preferences.getString('lastSurah') ?? 'الفاتحة';
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'تعذر تحميل بيانات القرآن. يرجى المحاولة مجددًا.';
      });
    }
  }

  Future<void> _refreshState() async {
    final preferences = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _lastPage = preferences.getInt('lastPage') ?? 1;
      _lastSurah =
          preferences.getString('lastSurah') ?? 'الفاتحة';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                    });
                    _loadAll();
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final screens = [
      HomeDashboardPage(
        lastPage: _lastPage,
        lastSurah: _lastSurah,
        repository: _repo,
        surahs: _surahs,
        onSwitchTab: (index) {
          setState(() {
            _tabIndex = index;
          });
        },
        onRefresh: _refreshState,
      ),
      SurahIndexPage(
        repository: _repo,
        surahs: _surahs,
        onReturn: _refreshState,
      ),
      BookmarksPage(
        repository: _repo,
        surahs: _surahs,
      ),
      AudioPage(
        surahs: _surahs,
      ),
      SettingsPage(
        isDark: widget.isDark,
        onDarkChanged: widget.onDarkChanged,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مُصحفي'),
      ),
      body: screens[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() {
            _tabIndex = index;
          });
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
