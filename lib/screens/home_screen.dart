import 'package:flutter/material.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import 'result_screen.dart';

class HomeScreen extends StatelessWidget {
  final ScanResult? latestResult;
  final VoidCallback onStartScan;
  final VoidCallback onOpenLab;

  const HomeScreen({
    super.key,
    required this.latestResult,
    required this.onStartScan,
    required this.onOpenLab,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // Header ringan
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF0D6B66), Color(0xFF0F4C5C)]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.water_drop_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      PkmData.brand,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 0.3),
                    ),
                    Text(
                      AppSupabaseService.isConfigured ? 'Cloud Supabase Aktif' : 'Mode Offline Lokal',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF566B69)),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Hero Card dengan 1 Tombol Aksi Utama
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D6B66), Color(0xFF0D4E5B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'PKM-KC • Skrining Non-Invasif ≤ 15 Menit',
                    style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Cek risiko burnout & hipertensi dari keringat',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2),
                ),
                const SizedBox(height: 8),
                Text(
                  'Arahkan kamera ke patch CORTIS-PRESS bersama kartu warna 2×3. AI akan mengoreksi pencahayaan secara otomatis.',
                  style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.88), height: 1.45),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onStartScan,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  label: const Text('Pindai Patch Sekarang', style: TextStyle(fontWeight: FontWeight.w700)),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0D6B66),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Hasil Terakhir (jika sudah scan)
          if (latestResult != null) ...[
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: cs.primaryContainer,
                  child: Icon(Icons.analytics_rounded, color: cs.primary),
                ),
                title: Text(latestResult!.riskTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text(
                  'ΔE₀₀: ${latestResult!.deltaEAfter} • Keyakinan ${latestResult!.confidence}%',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ResultScreen(result: latestResult!)),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 3 Langkah Singkat
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text('Cara Pakai Singkat', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _stepMini('1', 'Tempel', 'Lengan bawah\n≤ 60 μL'),
              const SizedBox(width: 10),
              _stepMini('2', 'Tunggu', 'Reaksi warna\n≤ 15 menit'),
              const SizedBox(width: 10),
              _stepMini('3', 'Pindai', 'Bersama kartu\nwarna 2×3'),
            ],
          ),

          const SizedBox(height: 14),

          Card(
            child: ListTile(
              leading: const Icon(Icons.science_rounded, color: Color(0xFF0D6B66)),
              title: const Text('Info PKM, Kurva Lab & PSS-10', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: const Text('Arsitektur 5 lapis, ISO 3160-2, & validasi relawan', style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenLab,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE9F4F2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Catatan Penting: ${PkmData.disclaimer}',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF284C49)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepMini(String num, String title, String sub) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: const Color(0xFFE0F1EF),
                child: Text(num, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF0D6B66))),
              ),
              const SizedBox(height: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 2),
              Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: Color(0xFF5D706E))),
            ],
          ),
        ),
      ),
    );
  }
}
