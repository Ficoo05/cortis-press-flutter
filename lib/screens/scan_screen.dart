import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import '../theme/jkn_theme.dart';
import 'result_screen.dart';

/// Layout Kamera gaya Apple iOS:
/// Viewfinder gelap penuh, pill status di atas, tombol Senter & Galeri,
/// dan tombol Shutter bulat besar di bagian bawah.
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
  int _reactionMinute = 15;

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
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _camReady = true;
      });
    } catch (_) {
      if (mounted) setState(() => _camError = true);
    }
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
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery);
    if (xfile == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await xfile.readAsBytes();
      final res = ColorAiService.analyzeImageBytes(
        bytes,
        curves: AppSupabaseService.getActiveCurves(),
        reactionMinute: _reactionMinute,
      );
      if (res != null && mounted) _openResult(res);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openDemoSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: JknColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Simulasi Demo Patch (Tanpa Alat Fisik)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(label: const Text('Stabil'), onPressed: () { Navigator.pop(context); _openResult(ColorAiService.runDemoScenario('stabil', 'led_warm')); }),
                  ActionChip(label: const Text('Burnout'), onPressed: () { Navigator.pop(context); _openResult(ColorAiService.runDemoScenario('burnout', 'led_warm')); }),
                  ActionChip(label: const Text('Hipertensi'), onPressed: () { Navigator.pop(context); _openResult(ColorAiService.runDemoScenario('hipertensi', 'led_warm')); }),
                  ActionChip(label: const Text('Risiko Ganda'), onPressed: () { Navigator.pop(context); _openResult(ColorAiService.runDemoScenario('ganda', 'led_warm')); }),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Menit Reaksi:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: JknColors.textMuted)),
              const SizedBox(height: 6),
              Row(
                children: [5, 10, 15].map((m) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('$m mnt'),
                    selected: _reactionMinute == m,
                    onSelected: (_) { setState(() => _reactionMinute = m); Navigator.pop(context); },
                  ),
                )).toList(),
              ),
            ],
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
            // Viewfinder Kamera Penuh
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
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
                                  ? 'Kamera tidak tersedia.\nGunakan tombol Galeri atau Demo di bawah.'
                                  : 'Menyiapkan kamera...',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 14),
                            ),
                          ),
                        ),
                      const CustomPaint(painter: _GuideFramePainter()),

                      // Floating Bar Atas Transparan (gaya iOS Camera)
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Menit ke-$_reactionMinute • AE ${_aeLocked ? "Terkunci" : "Auto"}',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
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

                      // Tip miring 10-15°
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.58),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Miringkan HP 10–15° agar film L5 tidak silau',
                              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ),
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

            // Dock Shutter Bulat Besar ala iOS Camera
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _dockAction(Icons.photo_library_outlined, 'Galeri', _pickGallery),
                  GestureDetector(
                    onTap: _camReady && !_busy
                        ? _captureAndAnalyze
                        : () => _openResult(ColorAiService.runDemoScenario('ganda', 'led_warm')),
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
                  _dockAction(Icons.tune_rounded, 'Demo', _openDemoSheet),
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
          color: Colors.black.withValues(alpha: 0.52),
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

    final pA = Paint()
      ..color = const Color(0xFFFF6EA8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final pB = Paint()
      ..color = const Color(0xFF64D2FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final pCard = Paint()
      ..color = const Color(0xFF5EE68A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.24, h * 0.42), width: w * 0.14, height: h * 0.10), pA);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.42, h * 0.42), width: w * 0.14, height: h * 0.10), pB);

    final cardRect = Rect.fromLTWH(w * 0.56, h * 0.34, w * 0.375, h * 0.24);
    canvas.drawRRect(RRect.fromRectAndRadius(cardRect, const Radius.circular(10)), pCard);
    for (var i = 1; i < 3; i++) {
      final dx = cardRect.left + cardRect.width * i / 3;
      canvas.drawLine(Offset(dx, cardRect.top), Offset(dx, cardRect.bottom), pCard..strokeWidth = 1.1);
    }
    canvas.drawLine(Offset(cardRect.left, cardRect.center.dy), Offset(cardRect.right, cardRect.center.dy), pCard..strokeWidth = 1.1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
