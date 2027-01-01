import 'package:flutter/material.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/lab_info_screen.dart';
import 'screens/scan_screen.dart';
import 'services/color_ai_service.dart';
import 'services/supabase_service.dart';
import 'theme/jkn_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSupabaseService.init();
  runApp(const CortisPressApp());
}

class CortisPressApp extends StatelessWidget {
  const CortisPressApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CORTIS-PRESS',
      debugShowCheckedModeBanner: false,
      theme: buildJknTheme(),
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
  int _labInitialTab = 0;
  ScanResult? _latestResult;

  void _onScanCompleted(ScanResult result) {
    setState(() => _latestResult = result);
  }

  void _goToTab(int idx, {int labTab = 0}) {
    setState(() {
      _index = idx;
      if (idx == 3) _labInitialTab = labTab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        latestResult: _latestResult,
        onStartScan: () => _goToTab(1),
        onOpenInfo: () => _goToTab(3, labTab: 0),
        onOpenPss10: () => _goToTab(3, labTab: 1),
      ),
      ScanScreen(onScanCompleted: _onScanCompleted),
      const HistoryScreen(),
      LabInfoScreen(
        key: ValueKey('lab_$_labInitialTab'),
        latestResult: _latestResult,
        initialTab: _labInitialTab,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: JknColors.surface,
          border: Border(top: BorderSide(color: JknColors.border)),
          boxShadow: [
            BoxShadow(color: Color(0x0A005B80), blurRadius: 12, offset: Offset(0, -3)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 69,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(0, Icons.home_outlined, Icons.home_rounded, 'Beranda'),
                _navItem(1, Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded, 'Scan AI'),
                _navItem(2, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Riwayat'),
                _navItem(3, Icons.science_outlined, Icons.science_rounded, 'Info & Lab'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData icon, IconData activeIcon, String label) {
    final active = _index == idx;
    final color = active ? JknColors.primary : JknColors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: () => _goToTab(idx),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              decoration: BoxDecoration(
                color: active ? JknColors.primaryTint : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(active ? activeIcon : icon, color: color, size: 22),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
