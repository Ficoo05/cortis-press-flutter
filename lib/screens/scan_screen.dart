import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import '../theme/jkn_theme.dart';
import 'result_screen.dart';

/// Layout Kamera v1.2 (Apple iOS + Protokol Ilmiah PKM-KC):
/// - Bingkai sudut hijau (┌ ┐ └ ┘) + zona Ø 5 mm + strip mini matte 6 kotak
/// - Zoom hardware 1× / 1.5× / 2× + slider halus (1.0× – 2.5×)
/// - Timer inkubasi ≤ 15 menit (pengingat menit 5, 10, 15) + toggle Stop-Flow L5
/// - Filter bias fisiologis 3 tap (jam, tidur, olahraga) sebelum analisis
/// - Flash/Torch, AE/AF Lock, Galeri, Shutter bulat besar, & Demo sheet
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

  double _zoom = 1.0;
  double _minZoom = 1.0;
  double _maxZoom = 2.5;

  // Protokol ilmiah PKM-KC
  int _reactionMinute = 15;
  bool _stopFlowOk = true;
  String _sleepLevel = 'mid'; // good | mid | low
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
      final ctrl = CameraController(back, ResolutionPreset.high, enableAudio: false);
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
    } catch (_) {
      if (mounted) setState(() => _camError = true);
    }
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                m == 15
                    ? 'Menit ke-15 tercapai — cek indikator Stop-Flow L5 lalu pindai!'
                    : 'Titik kalibrasi menit ke-$m tercapai.',
              ),
            ),
          );
        }
      });
      setState(() {});
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _timer = null;
      _elapsedSec = 0;
    });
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

  Future<void> _captureAndAnalyze() async {
    final c = _controller;
    if (c == null || !_camReady || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await c.takePicture();
      final bytes = await file.readAsBytes();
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memindai: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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

  void _openContextAndDemoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: JknColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Konteks Fisiologis & Demo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text('Durasi Tidur:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JknColors.textMuted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('≥ 7 jam'),
                      selected: _sleepLevel == 'good',
                      onSelected: (_) { setState(() => _sleepLevel = 'good'); setSheet(() {}); },
                    ),
                    ChoiceChip(
                      label: const Text('5–7 jam'),
                      selected: _sleepLevel == 'mid',
                      onSelected: (_) { setState(() => _sleepLevel = 'mid'); setSheet(() {}); },
                    ),
                    ChoiceChip(
                      label: const Text('< 5 jam'),
                      selected: _sleepLevel == 'low',
                      onSelected: (_) { setState(() => _sleepLevel = 'low'); setSheet(() {}); },
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Baru berolahraga (< 60 mnt)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  value: _recentExercise,
                  onChanged: (v) { setState(() => _recentExercise = v); setSheet(() {}); },
                ),
                const Divider(),
                const Text('Uji Demo Cepat (Tanpa Patch Fisik):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: JknColors.textMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(label: const Text('Stabil'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('stabil', 'led_warm')); }),
                    ActionChip(label: const Text('Burnout'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('burnout', 'led_warm')); }),
                    ActionChip(label: const Text('Hipertensi'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('hipertensi', 'led_warm')); }),
                    ActionChip(label: const Text('Risiko Ganda'), onPressed: () { Navigator.pop(ctx); _openResult(ColorAiService.runDemoScenario('ganda', 'led_warm')); }),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openResult(ScanResult res) {
    widget.onScanCompleted(res);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(result: res)));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0D),
      body: SafeArea(
        child: Column(
          children: [
            // Viewfinder Kamera Penuh dengan Corner Brackets
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_camReady && _controller != null)
                        CameraPreview(_controller!)
                      else
                        Container(
                          color: const Color(0xFF141418),
                          alignment: Alignment.center,
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _camError
                                  ? 'Kamera tidak tersedia.\nGunakan tombol Galeri atau Demo.'
                                  : 'Menyiapkan kamera...',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 14),
                            ),
                          ),
                        ),
                      const CustomPaint(painter: _GuideFramePainter()),

                      // Floating Bar Atas: Stop-Flow Pill + Flash + AE Lock
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: () => setState(() => _stopFlowOk = !_stopFlowOk),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _stopFlowOk
                                      ? const Color(0xCC113B22)
                                      : const Color(0xCC5C1018),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _stopFlowOk ? const Color(0xFF5EE68A) : const Color(0xFFFF8A8A),
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  _stopFlowOk ? '✓ Stop-Flow OK' : '⚠ Stop-Flow Belum',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                _roundCamBtn(
                                  _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                                  _torchOn ? const Color(0xFFFFD60A) : Colors.white,
                                  _camReady ? _toggleTorch : null,
                                ),
                                const SizedBox(width: 8),
                                _roundCamBtn(
                                  _aeLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                                  _aeLocked ? const Color(0xFF5EE68A) : Colors.white,
                                  _camReady ? _toggleExposureLock : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Overlay Bawah: Zoom Pills (1x / 1.5x / 2x) + Tips
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Row(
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
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: active ? Colors.black : Colors.white,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '12–18 cm • Miring 10–15°',
                                style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (_busy)
                        Container(
                          color: Colors.black54,
                          child: const Center(child: CircularProgressIndicator(color: Colors.white)),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Strip Timer Inkubasi ≤ 15 Menit
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, color: Color(0xFF64D2FF), size: 17),
                  const SizedBox(width: 6),
                  Text(
                    _fmtTimer(),
                    style: const TextStyle(color: Color(0xFF64D2FF), fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _toggleTimer,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      minimumSize: Size.zero,
                    ),
                    child: Text(_timer != null ? 'Jeda' : 'Mulai Timer', style: const TextStyle(fontSize: 11.5)),
                  ),
                  if (_elapsedSec > 0) ...[
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: _resetTimer,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white70,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Reset', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    'm-$_reactionMinute • ${_sleepLevel == 'low' ? '<5j' : (_sleepLevel == 'good' ? '≥7j' : '5-7j')}',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
            ),

            // Dock Shutter Bulat Besar ala iOS Camera
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _dockAction(Icons.photo_library_outlined, 'Galeri', _pickGallery),
                  GestureDetector(
                    onTap: _camReady && !_busy
                        ? _captureAndAnalyze
                        : () => _openResult(
                              ColorAiService.runDemoScenario('ganda', 'led_warm'),
                            ),
                    child: Container(
                      width: 72,
                      height: 72,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3.5),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _camReady ? Colors.white : JknColors.primary,
                        ),
                      ),
                    ),
                  ),
                  _dockAction(Icons.tune_rounded, 'Konteks', _openContextAndDemoSheet),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundCamBtn(IconData icon, Color fg, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.56),
        ),
        child: Icon(icon, color: fg, size: 19),
      ),
    );
  }

  Widget _dockAction(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _GuideFramePainter extends CustomPainter {
  const _GuideFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Green Corner Framing Brackets (┌ ┐ └ ┘) sesuai revisi gambar konsep
    final br = Paint()
      ..color = const Color(0xFF5EE68A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final left = w * 0.10;
    final top = h * 0.24;
    final right = w * 0.94;
    final bottom = h * 0.66;
    const len = 26.0;

    canvas.drawPath(
      Path()
        ..moveTo(left, top + len)..lineTo(left, top)..lineTo(left + len, top)
        ..moveTo(right - len, top)..lineTo(right, top)..lineTo(right, top + len)
        ..moveTo(left, bottom - len)..lineTo(left, bottom)..lineTo(left + len, bottom)
        ..moveTo(right - len, bottom)..lineTo(right, bottom)..lineTo(right, bottom - len),
      br,
    );

    // 2. Lingkaran Median Tengah Kanal A & B (Ø 5 mm)
    final pA = Paint()
      ..color = const Color(0xFFFF6EA8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final pB = Paint()
      ..color = const Color(0xFF64D2FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.24, h * 0.42), width: w * 0.12, height: h * 0.09), pA);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.42, h * 0.42), width: w * 0.12, height: h * 0.09), pB);

    // 3. Strip Referensi Mini Matte 6 Kotak (di samping patch, tidak permanen)
    final pCard = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final cardRect = Rect.fromLTWH(w * 0.56, h * 0.34, w * 0.34, h * 0.24);
    canvas.drawRRect(RRect.fromRectAndRadius(cardRect, const Radius.circular(8)), pCard);
    for (var i = 1; i < 3; i++) {
      final dx = cardRect.left + cardRect.width * i / 3;
      canvas.drawLine(Offset(dx, cardRect.top), Offset(dx, cardRect.bottom), pCard..strokeWidth = 0.9);
    }
    canvas.drawLine(Offset(cardRect.left, cardRect.center.dy), Offset(cardRect.right, cardRect.center.dy), pCard..strokeWidth = 0.9);

    void drawTag(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    drawTag('Patch (A & B)', Offset(w * 0.18, h * 0.295), Colors.white);
    drawTag('Strip Mini Matte', Offset(w * 0.56, h * 0.295), const Color(0xFF5EE68A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
