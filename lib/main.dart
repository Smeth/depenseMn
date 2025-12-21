import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialiser les locales pour DateFormat (erreur LocaleDataException)
  Intl.defaultLocale = 'fr_FR';
  await initializeDateFormatting('fr_FR', null);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  int _currentIndex = 0;
  ThemeMode _themeMode = ThemeMode.system;
  String _currencySymbol = '€';
  bool _hasExceededBudget = false;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    // Charger les paramètres sans bloquer l'affichage
    Future.microtask(_loadSettings);
    _pageController = PageController(initialPage: _currentIndex);
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
      final savedCurrency = prefs.getString('currency_symbol');
      final savedTheme = prefs.getString('theme_mode');

      if (!mounted) return;
      setState(() {
        _currencySymbol = savedCurrency ?? '€';
        _themeMode = _stringToThemeMode(savedTheme);
      });
    } catch (_) {
      // En cas d'erreur on garde les valeurs par défaut
    }
  }

  ThemeMode _stringToThemeMode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeToString(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  Future<void> _updateThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('theme_mode', _themeModeToString(mode));
    } catch (_) {
      // Ignorer les erreurs de persistance
    }
  }

  Future<void> _updateCurrency(String symbol) async {
    setState(() => _currencySymbol = symbol);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('currency_symbol', symbol);
    } catch (_) {
      // Ignorer les erreurs de persistance
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gestion de Dépenses',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: PageView(
          controller: _pageController,
          physics: const BouncingScrollPhysics(),
          onPageChanged: (int page) {
            setState(() => _currentIndex = page);
          },
          children: [
            HomeScreen(
              currencySymbol: _currencySymbol,
              onBudgetExceededChanged: (exceeded) {
                if (mounted && _hasExceededBudget != exceeded) {
                  setState(() => _hasExceededBudget = exceeded);
                }
              },
            ),
            StatisticsScreen(currencySymbol: _currencySymbol),
            SettingsScreen(
              currencySymbol: _currencySymbol,
              themeMode: _themeMode,
              onCurrencyChanged: _updateCurrency,
              onThemeChanged: _updateThemeMode,
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
            });
            _pageController.animateToPage(
              index,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            );
          },
          destinations: [
            NavigationDestination(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.home_outlined),
                  if (_hasExceededBudget)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              selectedIcon: const Icon(Icons.home),
              label: 'Accueil',
            ),
            const NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Statistiques',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Paramètres',
            ),
          ],
        ),
      ),
    );
  }
}
