import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/pkm_data.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import '../theme/jkn_theme.dart';
import 'result_screen.dart';

/// Pemindai REAL-TIME TANPA MEMOTRET (v2.0.0+8 — 3 Zona Trident):
/// - Bingkai DI TENGAH berbentuk alat 3-zona CORTIS-PRESS (Y-Plus / Trident)
/// - Kanal A (Kortisol/Burnout), Kanal C (pH terpisah), Kanal B (Na⁺/Cl⁻/Hipertensi)
/// - Begitu kamera diarahkan, AI langsung membaca 3 warna secara otomatis!
class ScanScreen extends StatefulWidget {
  final ValueChanged<ScanResult> onScanCompleted;
  const ScanScreen({super.key, required this.onScanCompleted});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  CameraController? _controller;
  bool _camReady = false;
  bool _camError = false;
  bool _aeLocked = false;
  bool _torchOn = false;
  bool _busy = false;
  bool _streaming = false;

  double _zoom = 1.0;
  double _minZoom = 1.0;
  double _maxZoom = 2.5;

  // Hasil live otomatis yang terus diperbarui saat kamera diarahkan
  ScanResult? _liveResult;
  DateTime _lastAnalyze = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _cooldownUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _livePaused = false;

  // Detektor kestabilan otomatis → otomatis muncul pop-up detail saat akurat!
  bool _autoPopupEnabled = true;
  bool _popupOpen = false;
  int _stableCount = 0; // butuh 3 pembacaan akurat berturut-turut (~1.2 dtk)
  ScanResult? _lastStableCandidate;

  // Protokol ilmiah PKM-KC
  int _reactionMinute = 15;
  bool _stopFlowOk = true;
  String _sleepLevel = 'mid';
  bool _recentExercise = false;

  // Timer inkubasi ≤ 15 menit
  Timer? _timer;
  int _elapsedSec = 0;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => _camError = true);
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final ctrl = CameraController(
        back,
        ResolutionPreset.medium, // cepat & ringan untuk live AI stream
        enableAudio: false,
      );
      await ctrl.initialize();
      await ctrl.setFlashMode(FlashMode.off);
      final minZ = await ctrl.getMinZoomLevel().catchError((_) => 1.0);
      final maxZ = await ctrl.getMaxZoomLevel().catchError((_) => 2.5);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _camReady = true;
        _minZoom = minZ;
        _maxZoom = maxZ > 2.5 ? 2.5 : (maxZ < 1.0 ? 1.0 : maxZ);
        _zoom = 1.0.clamp(_minZoom, _maxZoom);
      });
      await _startLiveStream();
    } catch (_) {
      if (mounted) setState(() => _camError = true);
    }
  }

  Future<void> _startLiveStream() async {
    final c = _controller;
    if (c == null || !_camReady || _streaming) return;
    _streaming = true;
    await c.startImageStream((CameraImage frame) {
      if (!mounted || _livePaused) return;
      final now = DateTime.now();
      // Baca warna live setiap 400 ms (halus & hemat baterai!)
      if (now.difference(_lastAnalyze).inMilliseconds < 400) return;
      _lastAnalyze = now;

      final res = ColorAiService.analyzeLiveCameraFrame(
        frame,
        curves: AppSupabaseService.getActiveCurves(),
        sensorOrientation: c.description.sensorOrientation,
        reactionMinute: _reactionMinute,
        stopFlowOk: _stopFlowOk,
        scanHour: now.hour,
        sleepLevel: _sleepLevel,
        recentExercise: _recentExercise,
      );
      if (res != null && mounted) {
        setState(() => _liveResult = res);
        _checkAutoPopup(res);
      }
    }).catchError((_) {
      _streaming = false;
    });
  }

  void _checkAutoPopup(ScanResult res) {
    if (!_autoPopupEnabled || _popupOpen || _livePaused) return;
    if (DateTime.now().isBefore(_cooldownUntil)) return;

    // Pastikan warna benar-benar akurat & bukan gambar acak/gelap
    final isAccurate = res.qualityGateStatus == 'READY' &&
        res.confidence >= 72 &&
        res.whiteLum >= 95 &&
        res.kanalA.curveDeltaE <= 12.0 &&
        res.kanalB.curveDeltaE <= 12.0 &&
        res.kanalC.curveDeltaE <= 12.0;

    if (!isAccurate) {
      if (_stableCount != 0) setState(() => _stableCount = 0);
      _lastStableCandidate = null;
      return;
    }

    if (_lastStableCandidate != null) {
      final dA = ColorAiService.deltaE2000(_lastStableCandidate!.kanalA.lab, res.kanalA.lab);
      final dB = ColorAiService.deltaE2000(_lastStableCandidate!.kanalB.lab, res.kanalB.lab);
      final dC = ColorAiService.deltaE2000(_lastStableCandidate!.kanalC.lab, res.kanalC.lab);
      if (dA < 6.5 && dB < 6.5 && dC < 6.5 && _lastStableCandidate!.riskCode == res.riskCode && _lastStableCandidate!.kanalC.level == res.kanalC.level) {
        _stableCount++;
      } else {
        _stableCount = 1;
      }
    } else {
      _stableCount = 1;
    }
    _lastStableCandidate = res;
    if (mounted) setState(() {});

    // Setelah 3 pembacaan akurat berturut-turut (~1,2 dtk) → otomatis buka pop-up detail!
    if (_stableCount >= 3) {
      _stableCount = 0;
      _showAutoDetailPopup(res);
    }
  }

  Future<void> _showAutoDetailPopup(ScanResult res) async {
    if (!mounted || _popupOpen) return;
    _popupOpen = true;
    widget.onScanCompleted(res);
    HapticFeedback.mediumImpact();

    final accent = _riskColor(res.riskCode);
    bool saving = false;
    String? savedMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: JknColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0xFFEAF9EE), borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      '✓ Terdeteksi Otomatis • ${res.confidence}%',
                      style: const TextStyle(color: Color(0xFF248A3D), fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Spacer(),
                  Text('Menit ke-${res.reactionMinute}', style: const TextStyle(fontSize: 11.5, color: JknColors.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(res.riskTitle, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: accent, height: 1.2)),
                    const SizedBox(height: 5),
                    Text(res.riskSummary, style: const TextStyle(fontSize: 13, color: JknColors.textDark)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _popupPctTile('Risiko Burnout', res.burnoutPct, res.kanalA.level, const Color(0xFFD82C7D))),
                  const SizedBox(width: 10),
                  Expanded(child: _popupPctTile('Risiko Hipertensi', res.hypertensionPct, res.kanalB.level, const Color(0xFF007AFF))),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Persentase menunjukkan indeks relatif skrining kolorimetri (bukan probabilitas diagnosis medis).',
                style: TextStyle(fontSize: 10.5, color: JknColors.textSoft),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _popupChannelTile('A • Kortisol', res.kanalA)),
                  const SizedBox(width: 8),
                  Expanded(child: _popupChannelTile('C • pH', res.kanalC)),
                  const SizedBox(width: 8),
                  Expanded(child: _popupChannelTile('B • Na⁺/Cl⁻', res.kanalB)),
                ],
              ),
              if (res.contextNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFFF5E0), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Konteks Fisiologis', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF8C5200))),
                      ...res.contextNotes.map((n) => Text('• $n', style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B4100)))),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text('Rekomendasi Skrining', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 6),
              ...res.recommendations.map(
                (rec) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 16, color: accent),
                      const SizedBox(width: 7),
                      Expanded(child: Text(rec, style: const TextStyle(fontSize: 12.8))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Detail Teknis AI (RGB / HSV / CIELAB / ΔE₀₀)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: JknColors.primary)),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Kanal A: ${res.kanalA.hex} • RGB(${res.kanalA.rgb.join(", ")}) • ΔE₀₀=${res.kanalA.curveDeltaE}\n'
                      'Kanal B: ${res.kanalB.hex} • RGB(${res.kanalB.rgb.join(", ")}) • ΔE₀₀=${res.kanalB.curveDeltaE}\n'
                      'Kanal C (pH): ${res.kanalC.hex} • pH ${res.kanalC.value} (${res.kanalC.level}) • ΔE₀₀=${res.kanalC.curveDeltaE}\n'
                      'Kalibrasi: ${res.calibrationMode} • ΔE₀₀ ${res.deltaEBefore} → ${res.deltaEAfter}',
                      style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: JknColors.textMuted, height: 1.45),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Pindai Ulang'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: saving || savedMsg != null
                          ? null
                          : () async {
                              setSheet(() => saving = true);
                              final m = await AppSupabaseService.saveScan(res);
                              setSheet(() {
                                saving = false;
                                savedMsg = m;
                              });
                            },
                      icon: Icon(savedMsg != null ? Icons.cloud_done_rounded : Icons.bookmark_add_rounded),
                      label: Text(savedMsg != null ? 'Tersimpan' : (saving ? 'Menyimpan...' : 'Simpan')),
                      style: FilledButton.styleFrom(
                        backgroundColor: JknColors.primary,
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Catatan: ${PkmData.disclaimer}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, color: JknColors.textSoft),
              ),
            ],
          ),
        ),
      ),
    );

    _popupOpen = false;
    _lastStableCandidate = null;
    // Beri jeda 1,8 detik sebelum mengunci ulang supaya tidak langsung pop-up terus
    _cooldownUntil = DateTime.now().add(const Duration(milliseconds: 1800));
  }

  Widget _popupPctTile(String title, int pct, String level, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$pct%', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: accent, height: 1.1)),
              const SizedBox(width: 6),
              Text(level, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: accent)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (pct / 100.0).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _popupChannelTile(String title, ChannelResult ch) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: JknColors.textMuted), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 5),
          Row(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(int.parse('FF${ch.hex.substring(1)}', radix: 16)),
                  border: Border.all(color: Colors.black12),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(ch.level, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text('${ch.value} ${ch.unit}', style: const TextStyle(fontSize: 10, color: JknColors.textMuted), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Future<void> _setZoom(double z) async {
    final target = z.clamp(_minZoom, _maxZoom);
    setState(() => _zoom = target);
    if (_controller != null && _camReady) {
      await _controller!.setZoomLevel(target).catchError((_) {});
    }
  }

  void _toggleTimer() {
    if (_timer != null) {
      _timer!.cancel();
      setState(() => _timer = null);
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsedSec++);
        final m = _elapsedSec ~/ 60;
        if (_elapsedSec % 60 == 0 && (m == 5 || m == 10 || m == 15)) {
          setState(() => _reactionMinute = m);
        }
      });
      setState(() {});
    }
  }

  String _fmtTimer() {
    final mm = (_elapsedSec ~/ 60).toString().padLeft(2, '0');
    final ss = (_elapsedSec % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  Future<void> _toggleExposureLock() async {
    final c = _controller;
    if (c == null || !_camReady) return;
    try {
      if (_aeLocked) {
        await c.setExposureMode(ExposureMode.auto);
        await c.setFocusMode(FocusMode.auto);
      } else {
        await c.setExposureMode(ExposureMode.locked);
        await c.setFocusMode(FocusMode.locked);
      }
      setState(() => _aeLocked = !_aeLocked);
    } catch (_) {}
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null || !_camReady) return;
    try {
      final next = !_torchOn;
      await c.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      setState(() => _torchOn = next);
    } catch (_) {}
  }

  Future<void> _pickGallery() async {
    final xfile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (xfile == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await xfile.readAsBytes();
      final res = ColorAiService.analyzeImageBytes(
        bytes,
        curves: AppSupabaseService.getActiveCurves(),
        reactionMinute: _reactionMinute,
        stopFlowOk: _stopFlowOk,
        scanHour: DateTime.now().hour,
        sleepLevel: _sleepLevel,
        recentExercise: _recentExercise,
      );
      if (res != null && mounted) _openResult(res);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openResult(ScanResult res) {
    widget.onScanCompleted(res);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(result: res)));
  }

  void _openContextSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: JknColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Konteks & Uji Demo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('≥ 7j tidur'),
                      selected: _sleepLevel == 'good',
                      onSelected: (_) { setState(() => _sleepLevel = 'good'); setSheet(() {}); },
                    ),
                    ChoiceChip(
                      label: const Text('5–7j'),
                      selected: _sleepLevel == 'mid',
                      onSelected: (_) { setState(() => _sleepLevel = 'mid'); setSheet(() {}); },
                    ),
                    ChoiceChip(
                      label: const Text('< 5j'),
                      selected: _sleepLevel == 'low',
                      onSelected: (_) { setState(() => _sleepLevel = 'low'); setSheet(() {}); },
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Baru berolahraga (< 60 mnt)', style: TextStyle(fontSize: 13.5)),
                  value: _recentExercise,
                  onChanged: (v) { setState(() => _recentExercise = v); setSheet(() {}); },
                ),
                const Divider(),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(label: const Text('Demo Stabil'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('stabil', 'd65')); }),
                    ActionChip(label: const Text('Burnout'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('burnout', 'd65')); }),
                    ActionChip(label: const Text('Hipertensi'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('hipertensi', 'd65')); }),
                    ActionChip(label: const Text('Risiko Ganda'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('ganda', 'd65')); }),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _riskColor(String code) {
    switch (code) {
      case 'STABIL':
        return const Color(0xFF34C759);
      case 'BURNOUT':
        return const Color(0xFFFF9F0A);
      case 'HIPERTENSI':
        return const Color(0xFFFF6961);
      default:
        return const Color(0xFFFF453A);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_controller != null && _streaming) {
      _controller!.stopImageStream().catchError((_) {});
    }
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = _liveResult;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0D),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Kamera Penuh
            if (_camReady && _controller != null)
              CameraPreview(_controller!)
            else
              Container(
                color: const Color(0xFF141418),
                alignment: Alignment.center,
                child: Text(
                  _camError ? 'Kamera tidak tersedia.\nGunakan tombol Galeri atau Demo.' : 'Menyiapkan kamera live AI...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),

            // 2. Bingkai Siluet Y-Channel CORTIS-PRESS tepat DI TENGAH (tanpa kotak warna samping!)
            const CustomPaint(painter: _CenteredYPatchPainter()),

            // 3. Bar Atas Transparan
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => setState(() => _stopFlowOk = !_stopFlowOk),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: _stopFlowOk ? const Color(0xCC0C3A1E) : const Color(0xCC5C1018),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _stopFlowOk ? const Color(0xFF5EE68A) : const Color(0xFFFF8A8A),
                        ),
                      ),
                      child: Text(
                        _stopFlowOk ? '● LIVE • Stop-Flow OK' : '⚠ Stop-Flow Belum',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      _roundBtn(_torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                          _torchOn ? const Color(0xFFFFD60A) : Colors.white, _camReady ? _toggleTorch : null),
                      const SizedBox(width: 8),
                      _roundBtn(_aeLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                          _aeLocked ? const Color(0xFF5EE68A) : Colors.white, _camReady ? _toggleExposureLock : null),
                    ],
                  ),
                ],
              ),
            ),

            // 4. Kartu Hasil LIVE REAL-TIME di Bawah (Update otomatis tanpa memotret!)
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Zoom Pills + Timer mini
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [1.0, 1.5, 2.0].map((z) {
                            final active = (_zoom - z).abs() < 0.15;
                            return GestureDetector(
                              onTap: () => _setZoom(z),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: active ? const Color(0xFFFFD60A) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  z == 1.5 ? '1.5×' : '${z.toInt()}×',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: active ? Colors.black : Colors.white),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      InkWell(
                        onTap: _toggleTimer,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '⏱ ${_fmtTimer()} ${_timer != null ? "⏸" : "▶"}',
                            style: const TextStyle(color: Color(0xFF64D2FF), fontFamily: 'monospace', fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Panel Live Deteksi Warna AI (Otomatis tanpa tombol jepret!)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xEB15181C),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (live == null)
                          const Text(
                            'Arahkan patch tepat ke bingkai huruf Y di tengah — AI langsung membaca warna otomatis...',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          )
                        else if (live.qualityGateStatus == 'BLOCKED')
                          Text(
                            '⚠ ${live.qualityGateLabel}\n${live.qualityGateMessage}',
                            style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 12, fontWeight: FontWeight.w600),
                          )
                        else ...[
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: _riskColor(live.riskCode)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  live.riskTitle,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${live.confidence}%',
                                style: const TextStyle(color: Color(0xFF64D2FF), fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // Indikator progres penguncian otomatis menuju pop-up detail
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: _autoPopupEnabled ? (_stableCount / 3.0).clamp(0.0, 1.0) : 0.0,
                              minHeight: 4,
                              backgroundColor: Colors.white.withValues(alpha: 0.14),
                              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF5EE68A)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _autoPopupEnabled
                                    ? (_stableCount > 0
                                        ? 'Mengunci otomatis (${_stableCount}/3)... tahan posisi'
                                        : 'Paskan patch agar pop-up detail terbuka otomatis')
                                    : 'Auto-popup dimatikan',
                                style: const TextStyle(color: Colors.white60, fontSize: 10),
                              ),
                              GestureDetector(
                                onTap: () => setState(() => _autoPopupEnabled = !_autoPopupEnabled),
                                child: Text(
                                  _autoPopupEnabled ? 'Auto: ON' : 'Auto: OFF',
                                  style: TextStyle(
                                    color: _autoPopupEnabled ? const Color(0xFF5EE68A) : Colors.white54,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: _liveColorChip('Burnout', live.burnoutPct, live.kanalA, const Color(0xFFFF6EA8))),
                              const SizedBox(width: 5),
                              Expanded(child: _liveColorChip('Tensi', live.hypertensionPct, live.kanalB, const Color(0xFF64D2FF))),
                              const SizedBox(width: 5),
                              Expanded(child: _livePhChip(live.kanalC)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _miniBarBtn(Icons.photo_library_outlined, 'Galeri', _pickGallery),
                            const SizedBox(width: 8),
                            _miniBarBtn(_livePaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                _livePaused ? 'Lanjut' : 'Tahan', () => setState(() => _livePaused = !_livePaused)),
                            const SizedBox(width: 8),
                            _miniBarBtn(Icons.tune_rounded, 'Konteks', _openContextSheet),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                onPressed: live == null ? null : () => _openResult(live),
                                style: FilledButton.styleFrom(
                                  backgroundColor: JknColors.primary,
                                  minimumSize: const Size.fromHeight(38),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Detail', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_busy)
              Container(color: Colors.black54, child: const Center(child: CircularProgressIndicator(color: Colors.white))),
          ],
        ),
      ),
    );
  }

  Widget _liveColorChip(String name, int pct, ChannelResult ch, Color barColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(int.parse('FF${ch.hex.substring(1)}', radix: 16)),
                  border: Border.all(color: Colors.white, width: 1.1),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              ),
              Text('$pct%', style: TextStyle(color: barColor, fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (pct / 100.0).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _livePhChip(ChannelResult ch) {
    final phNorm = ((ch.value - 4.5) / 3.5).clamp(0.0, 1.0);
    final phColor = Color(int.parse('FF${ch.hex.substring(1)}', radix: 16));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: phColor,
                  border: Border.all(color: Colors.white, width: 1.1),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text('pH ${ch.level}', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              ),
              Text('${ch.value}', style: const TextStyle(color: Color(0xFF5EE68A), fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: phNorm,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(phColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundBtn(IconData icon, Color fg, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.56)),
        child: Icon(icon, color: fg, size: 19),
      ),
    );
  }

  Widget _miniBarBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
          ],
        ),
      ),
    );
  }
}

/// Overlay siluet persis 3-ZONA (Trident Y-Plus):
/// Kanal A (kiri atas: Kortisol), Kanal C (tengah atas: pH), Kanal B (kanan atas: Na+/Cl-)
class _CenteredYPatchPainter extends CustomPainter {
  const _CenteredYPatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final boxRect = Rect.fromCenter(center: Offset(w * 0.50, h * 0.41), width: w * 0.80, height: w * 0.86);
    final boxPaint = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(RRect.fromRectAndRadius(boxRect, const Radius.circular(28)), boxPaint);

    final corner = Paint()
      ..color = const Color(0xFF5EE68A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    canvas.drawPath(
      Path()
        ..moveTo(boxRect.left, boxRect.top + len)..lineTo(boxRect.left, boxRect.top)..lineTo(boxRect.left + len, boxRect.top)
        ..moveTo(boxRect.right - len, boxRect.top)..lineTo(boxRect.right, boxRect.top)..lineTo(boxRect.right, boxRect.top + len)
        ..moveTo(boxRect.left, boxRect.bottom - len)..lineTo(boxRect.left, boxRect.bottom)..lineTo(boxRect.left + len, boxRect.bottom)
        ..moveTo(boxRect.right - len, boxRect.bottom)..lineTo(boxRect.right, boxRect.bottom)..lineTo(boxRect.right, boxRect.bottom - len),
      corner,
    );

    final aCenter = Offset(w * 0.27, h * 0.40);
    final cCenter = Offset(w * 0.50, h * 0.34);
    final bCenter = Offset(w * 0.73, h * 0.40);
    final fork = Offset(w * 0.50, h * 0.475);
    final inlet = Offset(w * 0.50, h * 0.57);

    final yLine = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(aCenter + const Offset(15, 15), fork, yLine);
    canvas.drawLine(cCenter + const Offset(0, 22), fork, yLine);
    canvas.drawLine(bCenter + const Offset(-15, 15), fork, yLine);
    canvas.drawLine(fork, inlet + const Offset(0, -16), yLine);

    final rZone = w * 0.092;
    canvas.drawCircle(aCenter, rZone, Paint()..color = const Color(0xFFFF6EA8)..style = PaintingStyle.stroke..strokeWidth = 2.8);
    canvas.drawCircle(cCenter, rZone * 0.94, Paint()..color = const Color(0xFF5EE68A)..style = PaintingStyle.stroke..strokeWidth = 2.8);
    canvas.drawCircle(bCenter, rZone, Paint()..color = const Color(0xFF64D2FF)..style = PaintingStyle.stroke..strokeWidth = 2.8);
    canvas.drawCircle(inlet, w * 0.064, Paint()..color = Colors.white.withValues(alpha: 0.8)..style = PaintingStyle.stroke..strokeWidth = 2.2);

    // Kotak putih kertas Whatman acuan Auto-WB (di dalam tepi atas bingkai patch)
    canvas.drawRect(
      Rect.fromCenter(center: Offset(w * 0.50, h * 0.245), width: 34, height: 14),
      Paint()..color = const Color(0x99FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 1.4,
    );

    void drawTag(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800, shadows: const [Shadow(color: Colors.black87, blurRadius: 4)]),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, 0));
    }

    drawTag('Kanal A', aCenter + Offset(0, rZone + 5), const Color(0xFFFF9EC6));
    drawTag('pH (C)', cCenter + Offset(0, -rZone * 0.94 - 14), const Color(0xFF9EFFB9));
    drawTag('Kanal B', bCenter + Offset(0, rZone + 5), const Color(0xFF9EE4FF));
    drawTag('Inlet', inlet + Offset(0, w * 0.072), Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
