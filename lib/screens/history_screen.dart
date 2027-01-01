import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final rows = await AppSupabaseService.loadScans();
    if (!mounted) return;
    setState(() {
      _items = rows;
      _loading = false;
    });
  }

  Color _badgeColor(String? code) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Pemindaian', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: 'Muat ulang'),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Belum ada riwayat tersimpan.\nLakukan pemindaian pada tab Scan lalu ketuk Simpan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF5D706E)),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final r = _items[i];
                      final color = _badgeColor(r['risk_code'] as String?);
                      final ts = (r['created_at'] ?? r['timestamp'] ?? '').toString();
                      final shortTs = ts.length >= 16 ? ts.substring(0, 16).replaceFirst('T', ' ') : ts;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 48,
                                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (r['risk_title'] ?? r['risk_code'] ?? '-').toString(),
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Burnout: ${r['burnout_pct'] ?? (r['kanal_a_value'] as num? ?? 0).round()}% • Hipertensi: ${r['hypertension_pct'] ?? ((((r['kanal_b_value'] as num? ?? 20) - 20) / 100) * 100).clamp(0, 100).round()}%',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1C1C1E)),
                                    ),
                                    Text(
                                      'Kortisol: ${r['kanal_a_value']} (${r['kanal_a_level']})${r['kanal_c_ph'] != null ? " • pH ${r['kanal_c_ph']}" : ""} • Cl⁻: ${r['kanal_b_value']} mM',
                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF4B615F)),
                                    ),
                                    Text(
                                      '$shortTs • ΔE₀₀ ${r['delta_e_after']}',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF6E8381)),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${r['confidence']}%',
                                style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
