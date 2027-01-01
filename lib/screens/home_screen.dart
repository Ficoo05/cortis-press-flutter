import 'package:flutter/material.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import '../theme/jkn_theme.dart';
import 'result_screen.dart';

class HomeScreen extends StatelessWidget {
  final ScanResult? latestResult;
  final VoidCallback onStartScan;
  final VoidCallback onOpenInfo;
  final VoidCallback onOpenPss10;

  const HomeScreen({
    super.key,
    required this.latestResult,
    required this.onStartScan,
    required this.onOpenInfo,
    required this.onOpenPss10,
  });

  void _showRefCard(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kartu Referensi Warna 2×3', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Foto patch CORTIS-PRESS berdampingan dengan kartu ini agar AI (CCM 3×4) menghilangkan bias lampu.',
              style: TextStyle(fontSize: 12.5, color: JknColors.textMuted),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.35,
              children: kReferencePatches
                  .map(
                    (p) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Color(int.parse('FF${p.hex.substring(1)}', radix: 16)),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: JknColors.border),
                      ),
                      child: Text(
                        p.id,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: (p.id == 'W' || p.id == 'Y') ? JknColors.textDark : Colors.white,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JknColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            // Large iOS Title Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CORTIS-PRESS',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: JknColors.textDark),
                      ),
                      Text(
                        AppSupabaseService.isConfigured ? 'Cloud Supabase Aktif' : 'Skrining Keringat • Mode Offline',
                        style: const TextStyle(fontSize: 12.5, color: JknColors.textMuted),
                      ),
                    ],
                  ),
                ),
                CircleAvatar(
                  radius: 20,
                  backgroundColor: JknColors.primaryTint,
                  child: IconButton(
                    icon: const Icon(Icons.info_outline_rounded, color: JknColors.primary, size: 20),
                    onPressed: onOpenInfo,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Hero Card with Real Illustration
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: JknColors.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 16, offset: Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.asset('assets/images/hero-patch.jpg', fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'PKM-KC • Non-Invasif ≤ 15 Menit',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: JknColors.textDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Skrining Dini Burnout & Hipertensi',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Tempel patch kertas bebas baterai (≤ 60 μL), lalu pindai bersama kartu warna 2×3.',
                          style: TextStyle(fontSize: 13, color: JknColors.textMuted),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: onStartScan,
                          icon: const Icon(Icons.camera_alt_rounded, size: 19),
                          label: const Text('Pindai Patch Sekarang', style: TextStyle(fontWeight: FontWeight.w700)),
                          style: FilledButton.styleFrom(
                            backgroundColor: JknColors.primary,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 4 Quick Icon Tiles (iOS style)
            Row(
              children: [
                _quickTile(Icons.qr_code_scanner_rounded, 'Scan AI', const Color(0xFF007AFF), onStartScan),
                const SizedBox(width: 9),
                _quickTile(Icons.grid_view_rounded, 'Kartu 2×3', const Color(0xFFD82C7D), () => _showRefCard(context)),
                const SizedBox(width: 9),
                _quickTile(Icons.psychology_alt_rounded, 'PSS-10', const Color(0xFFFF9500), onOpenPss10),
                const SizedBox(width: 9),
                _quickTile(Icons.science_rounded, 'Info Lab', const Color(0xFF34C759), onOpenInfo),
              ],
            ),

            const SizedBox(height: 14),

            // Latest Result Card
            if (latestResult != null) ...[
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: JknColors.primaryTint,
                    child: Icon(Icons.analytics_rounded, color: JknColors.primary),
                  ),
                  title: Text(latestResult!.riskTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text('Keyakinan ${latestResult!.confidence}% • ΔE₀₀ ${latestResult!.deltaEAfter}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(result: latestResult!))),
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Scan Guide Card with Illustration
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: JknColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 12, offset: Offset(0, 3))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.asset('assets/images/scan-guide.jpg', fit: BoxFit.cover),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AI Anti-Salah Saat Cahaya Kurang', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text(
                          '• Miringkan HP 10–15° agar film L5 tidak silau.\n• Low-Light Boost otomatis mengangkat cahaya redup.\n• Quality Gate menahan foto gelap agar hasil tidak keliru.',
                          style: TextStyle(fontSize: 12.5, color: JknColors.textMuted, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: JknColors.primaryTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Catatan Penting: ${PkmData.disclaimer}',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF0B3C75)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: JknColors.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2))],
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: Colors.white, size: 21),
              ),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: JknColors.textDark)),
            ],
          ),
        ),
      ),
    );
  }
}
