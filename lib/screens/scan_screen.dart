import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/color_ai_service.dart';
import '../services/supabase_service.dart';
import 'result_screen.dart';

/// Pemindai Kamera dengan Penguncian Exposure/Fokus + Guide Frame Y-Channel & Kartu 2×3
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
      await ctrl.setFlashMode(FlashMode.off); // Cegah silau film poliuretan L5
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
      if (res != null && mounted) {
        _openResult(res);
      }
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
      if (res != null && mounted) {
        _openResult(res);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _runDemo(String scenario) {
    final res = ColorAiService.runDemoScenario(scenario, 'led_warm');
    _openResult(res);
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
    return SafeArea(
      child: Column(
        children: [
          // Header simpel
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pindai Patch & Kartu Warna', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text('Posisikan Kanal A, B, dan kartu 2×3 tepat di bingkai', style: TextStyle(fontSize: 12, color: Color(0xFF566B69))),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: _camReady ? _toggleExposureLock : null,
                  icon: Icon(_aeLocked ? Icons.lock_rounded : Icons.lock_open_rounded),
                  tooltip: 'Kunci Exposure & Fokus',
                ),
              ],
            ),
          ),

          // Viewfinder + Overlay Guide Frame
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_camReady && _controller != null)
                      CameraPreview(_controller!)
                    else
                      Container(
                        color: const Color(0xFF132221),
                        alignment: Alignment.center,
                        child: Text(
                          _camError
                              ? 'Kamera tidak tersedia.\nGunakan tombol Galeri atau Demo di bawah.'
                              : 'Menyiapkan kamera...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                    const CustomPaint(painter: _GuideFramePainter()),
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

          // Kontrol bawah simpel
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Text('Menit reaksi:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('5 mnt'),
                      selected: _reactionMinute == 5,
                      onSelected: (_) => setState(() => _reactionMinute = 5),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('10 mnt'),
                      selected: _reactionMinute == 10,
                      onSelected: (_) => setState(() => _reactionMinute = 10),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('15 mnt'),
                      selected: _reactionMinute == 15,
                      onSelected: (_) => setState(() => _reactionMinute = 15),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Galeri'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _camReady && !_busy ? _captureAndAnalyze : () => _runDemo('ganda'),
                        icon: Icon(_camReady ? Icons.camera_alt_rounded : Icons.auto_awesome_rounded),
                        label: Text(_camReady ? 'Potret & Analisis' : 'Demo Analisis AI'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1496C9),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text('Demo: ', style: TextStyle(fontSize: 11.5, color: Color(0xFF566B69))),
                      ActionChip(label: const Text('Stabil'), onPressed: () => _runDemo('stabil')),
                      const SizedBox(width: 6),
                      ActionChip(label: const Text('Burnout'), onPressed: () => _runDemo('burnout')),
                      const SizedBox(width: 6),
                      ActionChip(label: const Text('Hipertensi'), onPressed: () => _runDemo('hipertensi')),
                      const SizedBox(width: 6),
                      ActionChip(label: const Text('Risiko Ganda'), onPressed: () => _runDemo('ganda')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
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
      ..color = const Color(0xFFE34B93)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final pB = Paint()
      ..color = const Color(0xFF3B9AE1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final pCard = Paint()
      ..color = const Color(0xFF00E5A8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    // Lingkaran Kanal A & Kanal B (cocok dengan koordinat sampleRegion)
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.24, h * 0.42), width: w * 0.14, height: h * 0.10), pA);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.42, h * 0.42), width: w * 0.14, height: h * 0.10), pB);

    // Kotak Kartu Referensi Warna 2×3
    final cardRect = Rect.fromLTWH(w * 0.56, h * 0.34, w * 0.375, h * 0.24);
    canvas.drawRRect(RRect.fromRectAndRadius(cardRect, const Radius.circular(8)), pCard);
    for (var i = 1; i < 3; i++) {
      final dx = cardRect.left + cardRect.width * i / 3;
      canvas.drawLine(Offset(dx, cardRect.top), Offset(dx, cardRect.bottom), pCard..strokeWidth = 1.1);
    }
    canvas.drawLine(
      Offset(cardRect.left, cardRect.center.dy),
      Offset(cardRect.right, cardRect.center.dy),
      pCard..strokeWidth = 1.1,
    );

    void drawLabel(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    drawLabel('Kanal A', Offset(w * 0.17, h * 0.34), const Color(0xFFFF8BC0));
    drawLabel('Kanal B', Offset(w * 0.35, h * 0.34), const Color(0xFF8CD0FF));
    drawLabel('Kartu Warna 2×3', Offset(w * 0.56, h * 0.305), const Color(0xFF5CFFD1));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
