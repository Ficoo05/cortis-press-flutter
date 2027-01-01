import 'package:flutter/material.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';

class LabInfoScreen extends StatefulWidget {
  final ScanResult? latestResult;
  final int initialTab;
  const LabInfoScreen({super.key, this.latestResult, this.initialTab = 0});

  @override
  State<LabInfoScreen> createState() => _LabInfoScreenState();
}

class _LabInfoScreenState extends State<LabInfoScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  final _volCtrl = TextEditingController();
  final _sysCtrl = TextEditingController(text: '120');
  final _diaCtrl = TextEditingController(text: '80');
  final List<int> _pss = List.filled(10, 1);
  bool _consent = false;
  int _comfort = 4;

  int get _pssTotal {
    var sum = 0;
    for (var i = 0; i < PkmData.pss10Items.length; i++) {
      final rev = PkmData.pss10Items[i]['rev'] as bool;
      sum += rev ? 4 - _pss[i] : _pss[i];
    }
    return sum;
  }

  Future<void> _saveValidation() async {
    if (!_consent || _volCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi kode relawan & centang informed consent.')),
      );
      return;
    }
    final msg = await AppSupabaseService.saveValidation(
      volunteerCode: _volCtrl.text.trim(),
      kanalA: widget.latestResult?.kanalA.value ?? 0,
      kanalB: widget.latestResult?.kanalB.value ?? 0,
      pss10: _pssTotal,
      systolic: int.tryParse(_sysCtrl.text) ?? 120,
      diastolic: int.tryParse(_diaCtrl.text) ?? 80,
      comfort: _comfort,
    );
    if (!mounted) return;
    _volCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _tabs.dispose();
    _volCtrl.dispose();
    _sysCtrl.dispose();
    _diaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Info PKM & Validasi Lab', style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Inovasi PKM'),
            Tab(text: 'Validasi PSS-10'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [_buildInfoTab(), _buildValidationTab()],
      ),
    );
  }

  Widget _buildInfoTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Epidemiologi SKI 2023 & WHO 2025
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.45,
          children: PkmData.epidemiology
              .map(
                (s) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s['value']!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF1496C9))),
                        Text(s['label']!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        Text('${s['sub']} (${s['source']})', style: const TextStyle(fontSize: 10, color: Color(0xFF607472))),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),

        const SizedBox(height: 16),
        const Text('Arsitektur 5 Lapis Patch (25 × 25 mm)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Image.asset('assets/images/layers-exploded.jpg', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 10),
        ...PkmData.fiveLayers.map(
          (l) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: l['color'] as Color,
                  child: Text(l['id'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
                title: Text(l['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                subtitle: Text('${l['material']}\n${l['func']}', style: const TextStyle(fontSize: 11.5)),
                isThreeLine: true,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),
        const Text('Kartu Referensi Warna Standar (2×3)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.5,
              children: kReferencePatches
                  .map(
                    (p) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Color(int.parse('FF${p.hex.substring(1)}', radix: 16)),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.black12),
                      ),
                      child: Text(
                        '${p.id}\n${p.hex}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: (p.id == 'W' || p.id == 'Y') ? Colors.black87 : Colors.white,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Kerangka Uji Akurasi & Validasi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('1. Konsistensi Optik: 3–4 HP Android, lampu putih/hangat/siang (ΔE₀₀ strip mini vs tanpa strip).', style: TextStyle(fontSize: 12)),
                SizedBox(height: 6),
                Text('2. Validasi Kimia & Kanal B (Cl⁻): UV-Vis / pH meter; cek interferensi pH (Kanal C) terhadap Cl⁻ (20–120 mM).', style: TextStyle(fontSize: 12)),
                SizedBox(height: 6),
                Text('3. Uji Model AI: pisahkan data latih/uji berdasarkan cahaya & perangkat (confusion matrix / MAE / R²).', style: TextStyle(fontSize: 12)),
                SizedBox(height: 6),
                Text('4. Pilot Uji Pakai: log jam, tidur, olahraga, tensimeter digital & kuesioner PSS-10.', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildValidationTab() {
    final score = _pssTotal;
    final cat = score >= 27 ? 'Tinggi' : (score >= 14 ? 'Sedang' : 'Rendah');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Uji Pembanding Relawan (BAB 3.6)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 10),
                TextField(
                  controller: _volCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kode Relawan (Anonim, mis. REL-01)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _sysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sistolik (mmHg)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _diaCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Diastolik (mmHg)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: _consent,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Informed consent relawan telah diperoleh', style: TextStyle(fontSize: 13)),
                  onChanged: (v) => setState(() => _consent = v ?? false),
                ),
                Row(
                  children: [
                    const Text('Kenyamanan Perekat: ', style: TextStyle(fontSize: 12.5)),
                    Expanded(
                      child: Slider(
                        value: _comfort.toDouble(),
                        min: 1,
                        max: 5,
                        divisions: 4,
                        label: '$_comfort/5',
                        onChanged: (v) => setState(() => _comfort = v.round()),
                      ),
                    ),
                    Text('$_comfort/5', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Kuesioner PSS-10 (0–4)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            Chip(label: Text('Skor: $score ($cat)', style: const TextStyle(fontWeight: FontWeight.w700))),
          ],
        ),
        ...List.generate(PkmData.pss10Items.length, (i) {
          final item = PkmData.pss10Items[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item['id']}. ${item['text']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Slider(
                    value: _pss[i].toDouble(),
                    min: 0,
                    max: 4,
                    divisions: 4,
                    label: '${_pss[i]}',
                    onChanged: (v) => setState(() => _pss[i] = v.round()),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _saveValidation,
          icon: const Icon(Icons.save_rounded),
          label: const Text('Simpan Data Validasi'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF1496C9),
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
