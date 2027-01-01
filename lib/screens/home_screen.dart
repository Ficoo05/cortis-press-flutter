import 'package:flutter/material.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import '../theme/jkn_theme.dart';
import 'result_screen.dart';

/// Beranda mengikuti struktur & token warna Figma:
/// "Mobile JKN — UI/UX Case Study & Redesign" (frame Home Page 714:2103)
/// - Header 74px (greeting + status cloud)
/// - Kartu Status Utama (~137px, gradient #005B80 → #26A8DB)
/// - 4 Menu Cepat Ikonik (Our Features)
/// - Carousel Informasi horizontal (320×140 style)
/// - Kartu Edukasi & Panduan vertikal (Latest news style)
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

  void _showReferenceCardDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kartu Referensi Warna 2×3', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
                          fontWeight: FontWeight.w800,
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
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(backgroundColor: JknColors.primary),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusTitle = latestResult?.riskTitle ?? 'Belum Ada Pemindaian';
    final statusSub = latestResult != null
        ? 'Kanal A: ${latestResult!.kanalA.level} • Kanal B: ${latestResult!.kanalB.level} • ΔE₀₀ ${latestResult!.deltaEAfter}'
        : 'Tempel patch ≤ 60 μL lalu pindai bersama kartu warna 2×3';

    return Scaffold(
      backgroundColor: JknColors.bg,
      body: Column(
        children: [
          // 1. Header ala Mobile JKN Redesign (74px + status bar safe area)
          Container(
            color: JknColors.surface,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 12, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [JknColors.primaryDeep, JknColors.primaryLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Halo, CORTIS-PRESS',
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: JknColors.textDark),
                      ),
                      Text(
                        AppSupabaseService.isConfigured
                            ? 'Terhubung ke Supabase Cloud'
                            : 'Mode Skrining Offline • PKM-KC',
                        style: const TextStyle(fontSize: 11.5, color: JknColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onOpenInfo,
                  icon: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: JknColors.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.notifications_none_rounded, color: JknColors.primaryDeep, size: 20),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                // 2. Hero Status Card (~137px feel, khas kartu peserta Mobile JKN Redesign)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: latestResult != null
                      ? () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ResultScreen(result: latestResult!)),
                          )
                      : onStartScan,
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [JknColors.primaryDeep, JknColors.primary, JknColors.primaryLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(color: Color(0x281496C9), blurRadius: 16, offset: Offset(0, 6)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                latestResult != null ? 'Skrining Terakhir • ${latestResult!.confidence}%' : 'Kartu Skrining Ganda',
                                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const Icon(Icons.verified_user_outlined, color: Colors.white70, size: 19),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Text(
                          statusTitle,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusSub,
                          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.88)),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: onStartScan,
                                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                                label: const Text('Pindai Patch Sekarang', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: JknColors.primaryDeep,
                                  minimumSize: const Size.fromHeight(40),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // 3. 4-Column Quick Features Row (Our Features — 4 × rounded icon tile)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _quickFeature(Icons.qr_code_scanner_rounded, 'Scan AI', JknColors.primary, onStartScan),
                    _quickFeature(Icons.palette_outlined, 'Kartu\nWarna', JknColors.kanalA, () => _showReferenceCardDialog(context)),
                    _quickFeature(Icons.psychology_alt_outlined, 'Tes\nPSS-10', JknColors.warning, onOpenPss10),
                    _quickFeature(Icons.science_outlined, 'Lab\nISO', JknColors.success, onOpenInfo),
                  ],
                ),

                const SizedBox(height: 24),

                // 4. Horizontal Carousel: Informasi (sesuai Mobile JKN 320×140 card row)
                const Text(
                  'Informasi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: JknColors.textDark),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 136,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _infoBannerCard(
                        badge: 'WHO 2025',
                        value: '43%',
                        title: 'Prevalensi Hipertensi RI',
                        desc: '~61,5 juta jiwa, tingkat terkendali baru 5%.',
                        bg: JknColors.primaryDeep,
                        accent: JknColors.primarySky,
                      ),
                      const SizedBox(width: 14),
                      _infoBannerCard(
                        badge: 'SKI 2023',
                        value: '91,3%',
                        title: 'Pola Konsumsi Kafein',
                        desc: 'Disertai 17,4% makanan asin & 11% berminyak.',
                        bg: JknColors.success,
                        accent: const Color(0xFF97D4B4),
                      ),
                      const SizedBox(width: 14),
                      _infoBannerCard(
                        badge: 'CORTIS-PRESS',
                        value: '≤ 15 mnt',
                        title: 'Patch 5 Lapis Bebas Baterai',
                        desc: 'Ukuran 25×25 mm, ≤ 60 μL keringat, bebas merkuri.',
                        bg: const Color(0xFF0F7DA8),
                        accent: JknColors.primaryTint,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // 5. Edukasi & Panduan (gaya "Latest news" + "Lainnya")
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Edukasi & Panduan',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: JknColors.textDark),
                    ),
                    TextButton(
                      onPressed: onOpenInfo,
                      child: const Text('Lihat Semua', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: JknColors.primary)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _newsCard(
                  tag: 'Kanal A • Burnout',
                  tagColor: JknColors.kanalA,
                  tagBg: const Color(0xFFFBEAF3),
                  title: 'Hubungan Kortisol Keringat & Stres Kronis',
                  desc: 'Stres berkepanjangan mengaktifkan aksis HPA yang meningkatkan kortisol (reagen BT–TMAH: kuning pucat → magenta).',
                  onTap: onOpenInfo,
                ),
                const SizedBox(height: 12),
                _newsCard(
                  tag: 'Kanal B • Hipertensi',
                  tagColor: JknColors.primaryDeep,
                  tagBg: JknColors.primaryTint,
                  title: 'Dinamika Natrium/Klorida (20–120 mM) & pH',
                  desc: 'Indikator bebas merkuri + bromothymol blue berubah dari kuning/biru ke merah bata/ungu sebagai sinyal retensi natrium.',
                  onTap: onOpenInfo,
                ),
                const SizedBox(height: 12),
                _newsCard(
                  tag: 'Catatan Penting',
                  tagColor: JknColors.warning,
                  tagBg: JknColors.warningSoft,
                  title: 'Alat Skrining Dini Preventif',
                  desc: PkmData.disclaimer,
                  onTap: onOpenInfo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickFeature(IconData icon, String label, Color accent, VoidCallback onTap) {
    return SizedBox(
      width: 78,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: JknColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: JknColors.border),
                boxShadow: const [
                  BoxShadow(color: Color(0x0D005B80), blurRadius: 8, offset: Offset(0, 3)),
                ],
              ),
              child: Icon(icon, color: accent, size: 26),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: JknColors.textDark, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoBannerCard({
    required String badge,
    required String value,
    required String title,
    required String desc,
    required Color bg,
    required Color accent,
  }) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
              ),
              Text(value, style: TextStyle(color: accent, fontSize: 22, fontWeight: FontWeight.w800)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _newsCard({
    required String tag,
    required Color tagColor,
    required Color tagBg,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: tagBg, borderRadius: BorderRadius.circular(999)),
                child: Text(tag, style: TextStyle(color: tagColor, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: JknColors.textDark)),
              const SizedBox(height: 4),
              Text(desc, style: const TextStyle(fontSize: 12, color: JknColors.textMuted, height: 1.4)),
            ],
          ),
        ),
      ),
    );
  }
}
