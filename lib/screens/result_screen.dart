import 'package:flutter/material.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';

/// Layar hasil dengan Progressive Disclosure:
/// Pengguna awam melihat 1 kartu besar yang jelas + 3 saran singkat.
/// Peneliti/juri dapat membuka "Lihat Detail Teknis AI" untuk RGB/HSV/CIELAB/ΔE00.
class ResultScreen extends StatefulWidget {
  final ScanResult result;
  const ResultScreen({super.key, required this.result});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saving = false;
  String? _savedMessage;

  Color _toneColor(String code) {
    switch (code) {
      case 'STABIL':
        return const Color(0xFF0C9D61);
      case 'BURNOUT':
        return const Color(0xFFFE9B0E);
      case 'HIPERTENSI':
        return const Color(0xFFEC6A2C);
      default:
        return const Color(0xFFEC2D30);
    }
  }

  Color _toneBg(String code) {
    switch (code) {
      case 'STABIL':
        return const Color(0xFFE5F5EC);
      case 'BURNOUT':
        return const Color(0xFFFFF7E1);
      case 'HIPERTENSI':
        return const Color(0xFFFFF1EB);
      default:
        return const Color(0xFFFEF2F2);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final msg = await AppSupabaseService.saveScan(widget.result);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _savedMessage = msg;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final fg = _toneColor(r.riskCode);
    final bg = _toneBg(r.riskCode);

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Skrining AI', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Quality Gate: Blokir hasil bila cahaya terlalu gelap!
          if (r.qualityGateStatus == 'BLOCKED') ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEAEA),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFD70015).withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('⚠ ${r.qualityGateLabel}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFFD70015))),
                  const SizedBox(height: 8),
                  Text(r.qualityGateMessage, style: const TextStyle(fontSize: 13.5, color: Color(0xFF5C1018))),
                  const SizedBox(height: 10),
                  ...r.qualityGateTips.map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $t', style: const TextStyle(fontSize: 12.5, color: Color(0xFF5C1018))),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Ulangi Foto'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ] else ...[
          // 1. Kartu Risiko Utama (Mudah Dipahami)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: fg.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Keyakinan ${r.confidence}% • Menit ke-${r.reactionMinute}',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  r.riskTitle,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: fg, height: 1.2),
                ),
                const SizedBox(height: 8),
                Text(r.riskSummary, style: const TextStyle(fontSize: 14, color: Color(0xFF1F2D2C))),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Persentase Indeks Risiko Burnout & Hipertensi
          Row(
            children: [
              Expanded(child: _pctRiskCard('Indeks Burnout', r.burnoutPct, r.kanalA.level, const Color(0xFFD82C7D))),
              const SizedBox(width: 10),
              Expanded(child: _pctRiskCard('Indeks Hipertensi', r.hypertensionPct, r.kanalB.level, const Color(0xFF007AFF))),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Indeks relatif skrining kolorimetri (0–100%), bukan probabilitas diagnosis klinis.',
            style: TextStyle(fontSize: 11, color: Color(0xFF6E8381)),
          ),

          const SizedBox(height: 12),

          // 2. Ringkasan 3 Kanal (Kortisol, pH Terpisah, Na⁺/Cl⁻)
          Row(
            children: [
              Expanded(child: _channelSimpleCard(r.kanalA, 'A • Kortisol', const Color(0xFFD82C7D))),
              const SizedBox(width: 8),
              Expanded(child: _channelSimpleCard(r.kanalC, 'C • pH', const Color(0xFF248A3D))),
              const SizedBox(width: 8),
              Expanded(child: _channelSimpleCard(r.kanalB, 'B • Na⁺/Cl⁻', const Color(0xFF007AFF))),
            ],
          ),

          const SizedBox(height: 14),

          // Konteks Fisiologis (Jam Sirkadian, Tidur, Olahraga)
          if (r.contextNotes.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5E0),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Konteks Fisiologis', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF8C5200))),
                  const SizedBox(height: 4),
                  ...r.contextNotes.map((n) => Text('• $n', style: const TextStyle(fontSize: 12, color: Color(0xFF6B4100)))),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 3. Rekomendasi Praktis
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Langkah yang Disarankan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 10),
                  ...r.recommendations.map(
                    (rec) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_rounded, size: 18, color: fg),
                          const SizedBox(width: 8),
                          Expanded(child: Text(rec, style: const TextStyle(fontSize: 13.5))),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 4. Tombol Simpan ke Riwayat / Supabase
          FilledButton.icon(
            onPressed: _saving || _savedMessage != null ? null : _save,
            icon: Icon(_savedMessage != null ? Icons.cloud_done_rounded : Icons.bookmark_add_rounded),
            label: Text(_savedMessage ?? (_saving ? 'Menyimpan...' : 'Simpan ke Riwayat')),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: const Color(0xFF1496C9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),

          const SizedBox(height: 14),

          // 5. Progressive Disclosure: Detail Teknis AI (Untuk Peneliti & Juri PKM)
          Card(
            child: ExpansionTile(
              title: const Text('Lihat Detail Teknis AI (RGB / HSV / CIELAB / ΔE₀₀)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              subtitle: Text('Kalibrasi ${r.calibrationMode}: ΔE₀₀ ${r.deltaEBefore} → ${r.deltaEAfter}'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                _techRow('Pencahayaan', r.lightingLabel),
                _techRow('Error Warna (ΔE₀₀)', '${r.deltaEBefore} → ${r.deltaEAfter}'),
                _techRow('Kanal A RGB / Hex', '${r.kanalA.rgb.join(", ")} (${r.kanalA.hex})'),
                _techRow('Kanal A HSV', '${r.kanalA.hsv.h}°, ${r.kanalA.hsv.s}%, ${r.kanalA.hsv.v}%'),
                _techRow('Kanal A CIELAB', 'L*${r.kanalA.lab.l} a*${r.kanalA.lab.a} b*${r.kanalA.lab.b}'),
                _techRow('Kanal C (pH) RGB', '${r.kanalC.rgb.join(", ")} (${r.kanalC.hex})'),
                _techRow('Kanal C (pH) HSV', '${r.kanalC.hsv.h}°, ${r.kanalC.hsv.s}%, ${r.kanalC.hsv.v}%'),
                _techRow('Kanal C (pH) CIELAB', 'L*${r.kanalC.lab.l} a*${r.kanalC.lab.a} b*${r.kanalC.lab.b}'),
                _techRow('Kanal B RGB / Hex', '${r.kanalB.rgb.join(", ")} (${r.kanalB.hex})'),
                _techRow('Kanal B HSV', '${r.kanalB.hsv.h}°, ${r.kanalB.hsv.s}%, ${r.kanalB.hsv.v}%'),
                _techRow('Kanal B CIELAB', 'L*${r.kanalB.lab.l} a*${r.kanalB.lab.a} b*${r.kanalB.lab.b}'),
                if (r.warnings.isNotEmpty) ...[
                  const Divider(),
                  ...r.warnings.map(
                    (w) => Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('⚠ $w', style: const TextStyle(fontSize: 12, color: Color(0xFF915404))),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Disclaimer Medis
          const Text(
            'Catatan Penting: ${PkmData.disclaimer}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: Color(0xFF5D706E)),
          ),
          const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }

  Widget _pctRiskCard(String title, int pct, String level, Color accent) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$pct%', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: accent)),
              const SizedBox(width: 6),
              Text(level, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (pct / 100.0).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _channelSimpleCard(ChannelResult ch, String tag, Color accent) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tag,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: accent),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                ch.level,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: accent),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 6),
            Text('${ch.value}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(
              ch.unit,
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF5A6E6C)),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Color(int.parse('FF${ch.hex.substring(1)}', radix: 16)),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.black12),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    ch.hex,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 9.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _techRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF506664))),
          ),
          Expanded(child: Text(val, style: const TextStyle(fontSize: 12, fontFamily: 'monospace'))),
        ],
      ),
    );
  }
}
