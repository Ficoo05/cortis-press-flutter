import 'package:flutter/material.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/lab_info_screen.dart';
import 'screens/scan_screen.dart';
import 'services/color_ai_service.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSupabaseService.init();
  runApp(const CortisPressApp());
}

class CortisPressApp extends StatelessWidget {
  const CortisPressApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0D6B66),
      brightness: Brightness.light,
      surface: const Color(0xFFF4F8F7),
    );

    return MaterialApp(
      title: 'CORTIS-PRESS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF4F8F7),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFDCE6E4)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          backgroundColor: Color(0xFFF4F8F7),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _index = 0;
  ScanResult? _latestResult;

  void _onScanCompleted(ScanResult result) {
    setState(() => _latestResult = result);
  }

  void _goToTab(int idx) => setState(() => _index = idx);

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        latestResult: _latestResult,
        onStartScan: () => _goToTab(1),
        onOpenLab: () => _goToTab(3),
      ),
      ScanScreen(onScanCompleted: _onScanCompleted),
      const HistoryScreen(),
      LabInfoScreen(latestResult: _latestResult),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFDDF0EE),
        onDestinationSelected: _goToTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_rounded),
            selectedIcon: Icon(Icons.qr_code_scanner_rounded),
            label: 'Scan',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.science_outlined),
            selectedIcon: Icon(Icons.science_rounded),
            label: 'Info & Lab',
          ),
        ],
      ),
    );
  }
}
