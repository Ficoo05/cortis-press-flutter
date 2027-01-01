import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../models/pkm_data.dart';

class LabColor {
  final double l;
  final double a;
  final double b;
  const LabColor(this.l, this.a, this.b);
}

class HsvColor {
  final double h;
  final double s;
  final double v;
  const HsvColor(this.h, this.s, this.v);
}

class RoiSample {
  final List<int> rgb;
  final double glarePct;
  final double homogeneity;
  const RoiSample({required this.rgb, required this.glarePct, required this.homogeneity});
}

class ChannelResult {
  final String key;
  final String label;
  final String unit;
  final List<int> rawRgb;
  final List<int> rgb;
  final String hex;
  final HsvColor hsv;
  final LabColor lab;
  final double value;
  final String level; // Rendah | Sedang | Tinggi
  final bool isHighMatrix;
  final String nearestLabel;
  final double curveDeltaE;
  final double glarePct;
  final String interpretation;

  const ChannelResult({
    required this.key,
    required this.label,
    required this.unit,
    required this.rawRgb,
    required this.rgb,
    required this.hex,
    required this.hsv,
    required this.lab,
    required this.value,
    required this.level,
    required this.isHighMatrix,
    required this.nearestLabel,
    required this.curveDeltaE,
    required this.glarePct,
    required this.interpretation,
  });
}

class ScanResult {
  final String id;
  final DateTime timestamp;
  final int reactionMinute;
  final bool isLabCalibrated;
  final String calibrationMode;
  final int confidence;
  final double deltaEBefore;
  final double deltaEAfter;
  final double exposureGain;
  final int whiteLum;
  final String qualityGateStatus; // READY | WARNING | BLOCKED
  final String qualityGateLabel;
  final String qualityGateMessage;
  final List<String> qualityGateTips;
  final bool stopFlowOk;
  final List<String> contextNotes;
  final String lightingLabel;
  final List<String> warnings;
  final ChannelResult kanalA;
  final ChannelResult kanalB;
  final ChannelResult kanalC; // Kanal C terpisah: pH keringat (bromothymol blue)
  final String riskCode; // STABIL | BURNOUT | HIPERTENSI | GANDA
  final String riskTitle;
  final String riskSummary;
  final List<String> recommendations;
  final String aiSummary;

  const ScanResult({
    required this.id,
    required this.timestamp,
    required this.reactionMinute,
    required this.isLabCalibrated,
    required this.calibrationMode,
    required this.confidence,
    required this.deltaEBefore,
    required this.deltaEAfter,
    required this.exposureGain,
    required this.whiteLum,
    required this.qualityGateStatus,
    required this.qualityGateLabel,
    required this.qualityGateMessage,
    required this.qualityGateTips,
    this.stopFlowOk = true,
    this.contextNotes = const [],
    required this.lightingLabel,
    required this.warnings,
    required this.kanalA,
    required this.kanalB,
    required this.kanalC,
    required this.riskCode,
    required this.riskTitle,
    required this.riskSummary,
    required this.recommendations,
    required this.aiSummary,
  });

  /// Persentase Indeks Risiko Skrining Burnout (0–100%) dari Kanal A (Kortisol BT–TMAH)
  /// Catatan ilmiah: merupakan indeks relatif kolorimetri, bukan probabilitas diagnosis klinis.
  int get burnoutPct => kanalA.value.clamp(0.0, 100.0).round();

  /// Persentase Indeks Risiko Skrining Hipertensi (0–100%) dari Kanal B (Cl⁻ 20–120 mM)
  int get hypertensionPct => (((kanalB.value - 20.0) / 100.0) * 100.0).clamp(0.0, 100.0).round();

  Map<String, dynamic> toJson() => {
        'id': id,
        'burnout_pct': burnoutPct,
        'hypertension_pct': hypertensionPct,
        'timestamp': timestamp.toIso8601String(),
        'reaction_minute': reactionMinute,
        'is_lab_calibrated': isLabCalibrated,
        'calibration_mode': calibrationMode,
        'confidence': confidence,
        'delta_e_before': deltaEBefore,
        'delta_e_after': deltaEAfter,
        'lighting_label': lightingLabel,
        'kanal_a_value': kanalA.value,
        'kanal_a_level': kanalA.level,
        'kanal_a_hex': kanalA.hex,
        'kanal_a_rgb': kanalA.rgb,
        'kanal_a_hsv': [kanalA.hsv.h, kanalA.hsv.s, kanalA.hsv.v],
        'kanal_a_lab': [kanalA.lab.l, kanalA.lab.a, kanalA.lab.b],
        'kanal_a_delta_e': kanalA.curveDeltaE,
        'kanal_b_value': kanalB.value,
        'kanal_b_level': kanalB.level,
        'kanal_b_hex': kanalB.hex,
        'kanal_b_rgb': kanalB.rgb,
        'kanal_b_hsv': [kanalB.hsv.h, kanalB.hsv.s, kanalB.hsv.v],
        'kanal_b_lab': [kanalB.lab.l, kanalB.lab.a, kanalB.lab.b],
        'kanal_b_delta_e': kanalB.curveDeltaE,
        'kanal_c_ph': kanalC.value,
        'kanal_c_level': kanalC.level,
        'kanal_c_hex': kanalC.hex,
        'risk_code': riskCode,
        'risk_title': riskTitle,
        'ai_summary': aiSummary,
      };
}

/// Mesin AI Kolorimetri CORTIS-PRESS (CIELAB + CIEDE2000 + CCM Affine 3×4)
class ColorAiService {
  static double _clamp(double v, [double lo = 0, double hi = 1]) =>
      v < lo ? lo : (v > hi ? hi : v);

  static int _clampByte(num v) => _clamp(v.toDouble(), 0, 255).round();

  static String rgbToHex(List<int> rgb) =>
      '#${rgb.map((c) => _clampByte(c).toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

  static double _srgbToLin(int c255) {
    final c = _clamp(c255 / 255.0);
    return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  static int _linToSrgb(double lin) {
    final c = _clamp(lin);
    final s = c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4).toDouble() - 0.055;
    return _clampByte(s * 255.0);
  }

  static List<double> rgbToLin(List<int> rgb) =>
      [_srgbToLin(rgb[0]), _srgbToLin(rgb[1]), _srgbToLin(rgb[2])];

  static HsvColor rgbToHsv(List<int> rgb) {
    final r = _clamp(rgb[0] / 255.0);
    final g = _clamp(rgb[1] / 255.0);
    final b = _clamp(rgb[2] / 255.0);
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    final d = mx - mn;
    double h = 0;
    if (d != 0) {
      if (mx == r) {
        h = ((g - b) / d) % 6;
      } else if (mx == g) {
        h = (b - r) / d + 2;
      } else {
        h = (r - g) / d + 4;
      }
      h *= 60;
      if (h < 0) h += 360;
    }
    return HsvColor(
      double.parse(h.toStringAsFixed(1)),
      double.parse((mx == 0 ? 0 : (d / mx) * 100).toStringAsFixed(1)),
      double.parse((mx * 100).toStringAsFixed(1)),
    );
  }

  static LabColor rgbToLab(List<int> rgb) {
    final lin = rgbToLin(rgb);
    final x = lin[0] * 0.4124564 + lin[1] * 0.3575761 + lin[2] * 0.1804375;
    final y = lin[0] * 0.2126729 + lin[1] * 0.7151522 + lin[2] * 0.0721750;
    final z = lin[0] * 0.0193339 + lin[1] * 0.1191920 + lin[2] * 0.9503041;
    double f(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    final fx = f(x / 0.95047);
    final fy = f(y / 1.00000);
    final fz = f(z / 1.08883);
    return LabColor(
      double.parse((116 * fy - 16).toStringAsFixed(2)),
      double.parse((500 * (fx - fy)).toStringAsFixed(2)),
      double.parse((200 * (fy - fz)).toStringAsFixed(2)),
    );
  }

  /// CIEDE2000 (ΔE00) — Sharma et al. (2005)
  static double deltaE2000(LabColor c1, LabColor c2) {
    const rad = math.pi / 180.0;
    const deg = 180.0 / math.pi;

    final c1c = math.sqrt(c1.a * c1.a + c1.b * c1.b);
    final c2c = math.sqrt(c2.a * c2.a + c2.b * c2.b);
    final cBar7 = math.pow((c1c + c2c) / 2, 7).toDouble();
    final g = 0.5 * (1 - math.sqrt(cBar7 / (cBar7 + math.pow(25, 7))));

    final a1p = (1 + g) * c1.a;
    final a2p = (1 + g) * c2.a;
    final c1p = math.sqrt(a1p * a1p + c1.b * c1.b);
    final c2p = math.sqrt(a2p * a2p + c2.b * c2.b);

    double hp(double a, double b) {
      if (a == 0 && b == 0) return 0;
      final h = math.atan2(b, a) * deg;
      return h >= 0 ? h : h + 360;
    }

    final h1p = hp(a1p, c1.b);
    final h2p = hp(a2p, c2.b);

    final dLp = c2.l - c1.l;
    final dCp = c2p - c1p;

    double dhp = 0;
    if (c1p * c2p != 0) {
      final diff = h2p - h1p;
      if (diff.abs() <= 180) {
        dhp = diff;
      } else if (diff > 180) {
        dhp = diff - 360;
      } else {
        dhp = diff + 360;
      }
    }
    final dHp = 2 * math.sqrt(c1p * c2p) * math.sin((dhp / 2) * rad);

    final lBarp = (c1.l + c2.l) / 2;
    final cBarp = (c1p + c2p) / 2;
    double hBarp = h1p + h2p;
    if (c1p * c2p != 0) {
      if ((h1p - h2p).abs() <= 180) {
        hBarp = (h1p + h2p) / 2;
      } else if (h1p + h2p < 360) {
        hBarp = (h1p + h2p + 360) / 2;
      } else {
        hBarp = (h1p + h2p - 360) / 2;
      }
    }

    final t = 1 -
        0.17 * math.cos((hBarp - 30) * rad) +
        0.24 * math.cos(2 * hBarp * rad) +
        0.32 * math.cos((3 * hBarp + 6) * rad) -
        0.20 * math.cos((4 * hBarp - 63) * rad);
    final dTheta = 30 * math.exp(-math.pow((hBarp - 275) / 25, 2));
    final cBarp7 = math.pow(cBarp, 7).toDouble();
    final rc = 2 * math.sqrt(cBarp7 / (cBarp7 + math.pow(25, 7)));
    final sl = 1 + (0.015 * math.pow(lBarp - 50, 2)) / math.sqrt(20 + math.pow(lBarp - 50, 2));
    final sc = 1 + 0.045 * cBarp;
    final sh = 1 + 0.015 * cBarp * t;
    final rt = -math.sin(2 * dTheta * rad) * rc;

    final tL = dLp / sl;
    final tC = dCp / sc;
    final tH = dHp / sh;
    return math.sqrt(tL * tL + tC * tC + tH * tH + rt * tC * tH);
  }

  /// Sampling piksel robust (trimmed mean buang 15% paling gelap & paling terang)
  static RoiSample sampleRegion(
    img.Image image, {
    required double nx, // koordinat ternormalisasi 0..1
    required double ny,
    required double nw,
    required double nh,
    bool circle = true,
  }) {
    final cx = (nx * image.width).round();
    final cy = (ny * image.height).round();
    final rx = math.max(2, (nw * image.width / 2).round());
    final ry = math.max(2, (nh * image.height / 2).round());

    final samples = <List<double>>[];
    var glare = 0;

    for (var y = math.max(0, cy - ry); y <= math.min(image.height - 1, cy + ry); y++) {
      for (var x = math.max(0, cx - rx); x <= math.min(image.width - 1, cx + rx); x++) {
        if (circle) {
          final dx = (x - cx) / rx;
          final dy = (y - cy) / ry;
          if (dx * dx + dy * dy > 1.0) continue;
        }
        final p = image.getPixel(x, y);
        final r = p.r.toDouble();
        final g = p.g.toDouble();
        final b = p.b.toDouble();
        if (r > 246 && g > 246 && b > 246) glare++;
        final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
        samples.add([r, g, b, lum]);
      }
    }

    if (samples.isEmpty) {
      return const RoiSample(rgb: [128, 128, 128], glarePct: 0, homogeneity: 0);
    }

    samples.sort((a, b) => a[3].compareTo(b[3]));
    final trim = (samples.length * 0.15).floor();
    final kept = samples.length > 10 ? samples.sublist(trim, samples.length - trim) : samples;

    double medianChannel(int ch) {
      final vals = kept.map((s) => s[ch]).toList()..sort();
      final m = vals.length ~/ 2;
      return vals.length.isOdd ? vals[m] : (vals[m - 1] + vals[m]) / 2.0;
    }

    final mr = medianChannel(0);
    final mg = medianChannel(1);
    final mb = medianChannel(2);

    double variance = 0;
    for (final s in kept) {
      final dr = s[0] - mr;
      final dg = s[1] - mg;
      final db = s[2] - mb;
      variance += dr * dr + dg * dg + db * db;
    }
    final std = math.sqrt(variance / kept.length / 3);

    return RoiSample(
      rgb: [_clampByte(mr), _clampByte(mg), _clampByte(mb)],
      glarePct: glare / samples.length * 100.0,
      homogeneity: _clamp(100 - std * 2.2, 0, 100),
    );
  }

  /// Analisis langsung dari bytes foto kamera/galeri sesuai posisi guide frame
  /// Analisis langsung dari piksel RGB mentah (dipakai oleh Live Camera Stream TANPA memotret!)
  /// Menggunakan latar kertas putih Whatman Grade 1 di dalam patch sebagai Auto White Balance
  /// (mode cepat tanpa kartu samping — untuk uji lab kuantitatif tetap bandingkan dgn strip mini matte).
  static ScanResult analyzePatchCenterOnly({
    required RoiSample kanalARoi,
    required RoiSample kanalBRoi,
    required RoiSample kanalCRoi,
    required RoiSample paperWhiteRoi,
    required CalibrationCurveSet curves,
    bool lowLightBoost = true,
    int reactionMinute = 15,
    bool stopFlowOk = true,
    int? scanHour,
    String sleepLevel = 'mid',
    bool recentExercise = false,
  }) {
    // Susun referensi sintetis berbasis putih kertas Whatman L3 (Auto-WB adaptif tanpa kartu samping)
    final wp = paperWhiteRoi.rgb;
    final wl = (0.2126 * wp[0] + 0.7152 * wp[1] + 0.0722 * wp[2]).clamp(1.0, 255.0);
    final tgtW = kReferencePatches.first.rgb; // [242, 242, 240]

    // Estimasi warna patch referensi di bawah pencahayaan saat ini
    final gains = [
      (wp[0] / tgtW[0]).clamp(0.15, 2.0),
      (wp[1] / tgtW[1]).clamp(0.15, 2.0),
      (wp[2] / tgtW[2]).clamp(0.15, 2.0),
    ];

    final syntheticRef = <String, RoiSample>{
      for (final p in kReferencePatches)
        p.id: RoiSample(
          rgb: p.id == 'W'
              ? wp
              : [
                  _clampByte(p.rgb[0] * gains[0]),
                  _clampByte(p.rgb[1] * gains[1]),
                  _clampByte(p.rgb[2] * gains[2]),
                ],
          glarePct: paperWhiteRoi.glarePct,
          homogeneity: paperWhiteRoi.homogeneity,
        ),
    };

    final res = analyzeSamples(
      measuredPatches: syntheticRef,
      kanalARoi: kanalARoi,
      kanalBRoi: kanalBRoi,
      kanalCRoi: kanalCRoi,
      curves: curves,
      lowLightBoost: lowLightBoost,
      reactionMinute: reactionMinute,
      stopFlowOk: stopFlowOk,
      scanHour: scanHour,
      sleepLevel: sleepLevel,
      recentExercise: recentExercise,
    );

    // Tambahkan catatan ilmiah transparan bila cahaya cukup gelap atau mode Auto-WB aktif
    final updatedWarnings = [
      ...res.warnings,
      'Mode Live Patch-Only 3-Zona: kalibrasi memakai putih kertas Whatman (luminansi ${wl.round()}/255).',
    ];

    return ScanResult(
      id: res.id,
      timestamp: res.timestamp,
      reactionMinute: res.reactionMinute,
      isLabCalibrated: res.isLabCalibrated,
      calibrationMode: 'auto-wb-patch-3z',
      confidence: res.confidence,
      deltaEBefore: res.deltaEBefore,
      deltaEAfter: res.deltaEAfter,
      exposureGain: res.exposureGain,
      whiteLum: res.whiteLum,
      qualityGateStatus: res.qualityGateStatus,
      qualityGateLabel: res.qualityGateLabel,
      qualityGateMessage: res.qualityGateMessage,
      qualityGateTips: res.qualityGateTips,
      stopFlowOk: res.stopFlowOk,
      contextNotes: res.contextNotes,
      lightingLabel: res.lightingLabel,
      warnings: updatedWarnings,
      kanalA: res.kanalA,
      kanalB: res.kanalB,
      kanalC: res.kanalC,
      riskCode: res.riskCode,
      riskTitle: res.riskTitle,
      riskSummary: res.riskSummary,
      recommendations: res.recommendations,
      aiSummary: res.aiSummary,
    );
  }

  /// Sampling cepat dari bytes foto Galeri pada posisi BINGKAI Y-CHANNEL DI TENGAH
  static ScanResult? analyzeImageBytes(
    Uint8List bytes, {
    required CalibrationCurveSet curves,
    int reactionMinute = 15,
    bool stopFlowOk = true,
    int? scanHour,
    String sleepLevel = 'mid',
    bool recentExercise = false,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final resized = decoded.width > 960 ? img.copyResize(decoded, width: 960) : decoded;

    // Koordinat tepat di tengah mengikuti bentuk 3-zona (Trident Y-Plus):
    // Kanal A (kiri atas: Kortisol), Kanal C (tengah atas: pH), Kanal B (kanan atas: Cl-)
    final kanalARoi = sampleRegion(resized, nx: 0.27, ny: 0.40, nw: 0.13, nh: 0.13, circle: true);
    final kanalCRoi = sampleRegion(resized, nx: 0.50, ny: 0.34, nw: 0.12, nh: 0.12, circle: true);
    final kanalBRoi = sampleRegion(resized, nx: 0.73, ny: 0.40, nw: 0.13, nh: 0.13, circle: true);
    final paperWhiteRoi = sampleRegion(resized, nx: 0.50, ny: 0.245, nw: 0.14, nh: 0.05, circle: false);

    return analyzePatchCenterOnly(
      kanalARoi: kanalARoi,
      kanalBRoi: kanalBRoi,
      kanalCRoi: kanalCRoi,
      paperWhiteRoi: paperWhiteRoi,
      curves: curves,
      reactionMinute: reactionMinute,
      stopFlowOk: stopFlowOk,
      scanHour: scanHour,
      sleepLevel: sleepLevel,
      recentExercise: recentExercise,
    );
  }

  /// Sampling langsung dari CameraImage YUV420 / BGRA8888 (real-time tanpa memotret!)
  static ScanResult? analyzeLiveCameraFrame(
    dynamic cameraImage, {
    required CalibrationCurveSet curves,
    int sensorOrientation = 90,
    int reactionMinute = 15,
    bool stopFlowOk = true,
    int? scanHour,
    String sleepLevel = 'mid',
    bool recentExercise = false,
  }) {
    try {
      final int w = cameraImage.width as int;
      final int h = cameraImage.height as int;
      final List planes = cameraImage.planes as List;
      if (planes.isEmpty) return null;

      // Helper konversi satu piksel ke RGB dari BGRA (iOS) atau YUV420 (Android)
      List<int> pixelAt(int x, int y) {
        final cx = x.clamp(0, w - 1);
        final cy = y.clamp(0, h - 1);
        if (planes.length == 1) {
          // BGRA8888 (iOS)
          final p0 = planes[0];
          final Uint8List bytes = p0.bytes as Uint8List;
          final int rowStride = p0.bytesPerRow as int;
          final idx = cy * rowStride + cx * 4;
          if (idx + 2 >= bytes.length) return [128, 128, 128];
          return [bytes[idx + 2], bytes[idx + 1], bytes[idx]];
        }
        // YUV420 (Android)
        final pY = planes[0];
        final pU = planes[1];
        final pV = planes[2];
        final Uint8List yBytes = pY.bytes as Uint8List;
        final Uint8List uBytes = pU.bytes as Uint8List;
        final Uint8List vBytes = pV.bytes as Uint8List;
        final int yStride = pY.bytesPerRow as int;
        final int uvStride = pU.bytesPerRow as int;
        final int uvPixStride = (pU.bytesPerPixel as int?) ?? 1;

        final yIdx = cy * yStride + cx;
        final uvIdx = (cy ~/ 2) * uvStride + (cx ~/ 2) * uvPixStride;
        if (yIdx >= yBytes.length || uvIdx >= uBytes.length || uvIdx >= vBytes.length) {
          return [128, 128, 128];
        }
        final yp = yBytes[yIdx].toDouble();
        final up = uBytes[uvIdx].toDouble() - 128.0;
        final vp = vBytes[uvIdx].toDouble() - 128.0;
        final r = _clampByte(yp + 1.402 * vp);
        final g = _clampByte(yp - 0.344136 * up - 0.714136 * vp);
        final b = _clampByte(yp + 1.772 * up);
        return [r, g, b];
      }

      // Perhatikan rotasi sensor kamera Android (umumnya landscape 90° di-preview portrait):
      // Untuk frame landscape (w > h), tukar koordinat portrait → sensor!
      RoiSample sampleNorm(double px, double py, double radiusNorm) {
        final samples = <List<double>>[];
        int glare = 0;
        const steps = 7; // grid 7×7 = 49 titik (super cepat < 2 ms per frame!)
        for (var iy = -steps ~/ 2; iy <= steps ~/ 2; iy++) {
          for (var ix = -steps ~/ 2; ix <= steps ~/ 2; ix++) {
            final nx = px + (ix / steps) * radiusNorm * 2;
            final ny = py + (iy / steps) * radiusNorm * 2;
            // Pemetaan koordinat portrait ke orientasi sensor kamera Android/iOS
            int sx;
            int sy;
            if (w > h && sensorOrientation == 270) {
              sx = ((1.0 - ny) * w).round();
              sy = (nx * h).round();
            } else if (w > h) {
              sx = (ny * w).round();
              sy = ((1.0 - nx) * h).round();
            } else {
              sx = (nx * w).round();
              sy = (ny * h).round();
            }
            final rgb = pixelAt(sx, sy);
            if (rgb[0] > 246 && rgb[1] > 246 && rgb[2] > 246) glare++;
            final lum = 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2];
            samples.add([rgb[0].toDouble(), rgb[1].toDouble(), rgb[2].toDouble(), lum]);
          }
        }
        samples.sort((a, b) => a[3].compareTo(b[3]));
        final trim = (samples.length * 0.15).floor();
        final kept = samples.length > 10 ? samples.sublist(trim, samples.length - trim) : samples;
        double med(int ch) {
          final vals = kept.map((e) => e[ch]).toList()..sort();
          final m = vals.length ~/ 2;
          return vals.length.isOdd ? vals[m] : (vals[m - 1] + vals[m]) / 2.0;
        }
        return RoiSample(
          rgb: [_clampByte(med(0)), _clampByte(med(1)), _clampByte(med(2))],
          glarePct: glare / samples.length * 100.0,
          homogeneity: 90,
        );
      }

      // Sesuai posisi overlay 3-zona di tengah layar portrait:
      final kanalARoi = sampleNorm(0.27, 0.40, 0.045);
      final kanalCRoi = sampleNorm(0.50, 0.34, 0.045);
      final kanalBRoi = sampleNorm(0.73, 0.40, 0.045);
      final paperWhiteRoi = sampleNorm(0.50, 0.245, 0.035);

      return analyzePatchCenterOnly(
        kanalARoi: kanalARoi,
        kanalBRoi: kanalBRoi,
        kanalCRoi: kanalCRoi,
        paperWhiteRoi: paperWhiteRoi,
        curves: curves,
        reactionMinute: reactionMinute,
        stopFlowOk: stopFlowOk,
        scanHour: scanHour,
        sleepLevel: sleepLevel,
        recentExercise: recentExercise,
      );
    } catch (_) {
      return null;
    }
  }

  static List<double>? _solve4x4(List<List<double>> a, List<double> b) {
    final m = List.generate(4, (i) => [...a[i], b[i]]);
    for (var i = 0; i < 4; i++) {
      var pivot = i;
      for (var r = i + 1; r < 4; r++) {
        if (m[r][i].abs() > m[pivot][i].abs()) pivot = r;
      }
      if (m[pivot][i].abs() < 1e-10) return null;
      final tmp = m[i];
      m[i] = m[pivot];
      m[pivot] = tmp;

      final div = m[i][i];
      for (var c = i; c <= 4; c++) {
        m[i][c] /= div;
      }
      for (var r = 0; r < 4; r++) {
        if (r == i) continue;
        final factor = m[r][i];
        for (var c = i; c <= 4; c++) {
          m[r][c] -= factor * m[i][c];
        }
      }
    }
    return m.map((row) => row[4]).toList();
  }

  static ScanResult analyzeSamples({
    required Map<String, RoiSample> measuredPatches,
    required RoiSample kanalARoi,
    required RoiSample kanalBRoi,
    RoiSample? kanalCRoi,
    required CalibrationCurveSet curves,
    bool lowLightBoost = true,
    int reactionMinute = 15,
    bool stopFlowOk = true,
    int? scanHour,
    String sleepLevel = 'mid',
    bool recentExercise = false,
  }) {
    final wPatch = measuredPatches['W']!;
    final rawWhiteLum = (0.2126 * wPatch.rgb[0] + 0.7152 * wPatch.rgb[1] + 0.0722 * wPatch.rgb[2]).round();
    final wLinRaw = rgbToLin(wPatch.rgb);
    final wTgt = rgbToLin(kReferencePatches.first.rgb);

    // Adaptive Low-Light Rescue
    double exposureGain = 1.0;
    if (lowLightBoost && rawWhiteLum < 168 && rawWhiteLum > 22) {
      final avgLin = (wLinRaw[0] + wLinRaw[1] + wLinRaw[2]) / 3.0;
      final tgtLin = (wTgt[0] + wTgt[1] + wTgt[2]) / 3.0;
      exposureGain = _clamp(tgtLin / math.max(0.05, avgLin), 1.0, 3.6);
    }

    List<double> boostLin(List<double> lin) => lin.map((v) => _clamp(v * exposureGain, 0, 1)).toList();
    final wLin = boostLin(wLinRaw);
    final wbGain = List.generate(3, (c) => _clamp(wTgt[c] / math.max(0.06, wLin[c]), 0.45, 3.2));

    // Ridge-regularized CCM Affine 3×4
    const lambda = 0.005;
    final xtx = List.generate(4, (_) => List.filled(4, 0.0));
    final rows = kReferencePatches.map((tp) {
      final ml = boostLin(rgbToLin(measuredPatches[tp.id]!.rgb));
      return [ml[0], ml[1], ml[2], 1.0];
    }).toList();

    for (var i = 0; i < 4; i++) {
      for (var j = 0; j < 4; j++) {
        double s = 0;
        for (final r in rows) {
          s += r[i] * r[j];
        }
        xtx[i][j] = s;
      }
      xtx[i][i] += lambda;
    }

    var mode = 'white-balance';
    List<List<double>> matrix = [
      [wbGain[0] * exposureGain, 0, 0, 0],
      [0, wbGain[1] * exposureGain, 0, 0],
      [0, 0, wbGain[2] * exposureGain, 0],
    ];

    final solved = <List<double>>[];
    var ok = true;
    for (var c = 0; c < 3; c++) {
      final prior = [c == 0 ? wbGain[0] : 0.0, c == 1 ? wbGain[1] : 0.0, c == 2 ? wbGain[2] : 0.0, 0.0];
      final xty = List.filled(4, 0.0);
      for (var i = 0; i < 4; i++) {
        double s = 0;
        for (var k = 0; k < kReferencePatches.length; k++) {
          s += rows[k][i] * rgbToLin(kReferencePatches[k].rgb)[c];
        }
        xty[i] = s + lambda * prior[i];
      }
      final w = _solve4x4(xtx, xty);
      if (w == null || w.any((v) => !v.isFinite || v.abs() > 4.5)) {
        ok = false;
        break;
      }
      solved.add(w);
    }
    if (ok) {
      matrix = solved
          .map((row) => [row[0] * exposureGain, row[1] * exposureGain, row[2] * exposureGain, row[3]])
          .toList();
      mode = 'ccm-3x4';
    }

    List<int> applyColor(List<int> rgb) {
      final lin = rgbToLin(rgb);
      return matrix
          .map((row) => _linToSrgb(row[0] * lin[0] + row[1] * lin[1] + row[2] * lin[2] + row[3]))
          .toList();
    }

    double sumBefore = 0, sumAfter = 0;
    for (final tp in kReferencePatches) {
      final mr = measuredPatches[tp.id]!.rgb;
      final cr = applyColor(mr);
      final tLab = rgbToLab(tp.rgb);
      sumBefore += deltaE2000(rgbToLab(mr), tLab);
      sumAfter += deltaE2000(rgbToLab(cr), tLab);
    }
    final dEBefore = double.parse((sumBefore / kReferencePatches.length).toStringAsFixed(2));
    final dEAfter = double.parse((sumAfter / kReferencePatches.length).toStringAsFixed(2));

    // Diagnosis pencahayaan
    final rbRatio = wPatch.rgb[0] / math.max(1, wPatch.rgb[2]);
    final lum = 0.2126 * wPatch.rgb[0] + 0.7152 * wPatch.rgb[1] + 0.0722 * wPatch.rgb[2];
    String lightingLabel = 'Cahaya Netral (Optimal)';
    if (rbRatio > 1.18) {
      lightingLabel = 'Bias LED Hangat / Kuning';
    } else if (rbRatio < 0.84) {
      lightingLabel = 'Bias Dingin / Kebiruan';
    } else if (lum < 120) {
      lightingLabel = 'Pencahayaan Redup';
    } else if (lum > 248 || wPatch.glarePct > 18) {
      lightingLabel = 'Silau / Terlalu Terang';
    }

    final chA = _evalChannel(
      key: 'kanalA',
      label: 'Kortisol (Burnout)',
      unit: 'ng/mL (Indeks)',
      rawRgb: kanalARoi.rgb,
      calRgb: applyColor(kanalARoi.rgb),
      points: curves.kanalA,
      rendahMax: 35,
      sedangMax: 65,
      glarePct: kanalARoi.glarePct,
    );

    final chB = _evalChannel(
      key: 'kanalB',
      label: 'Cl⁻ (Klorida)',
      unit: 'mM Cl⁻',
      rawRgb: kanalBRoi.rgb,
      calRgb: applyColor(kanalBRoi.rgb),
      points: curves.kanalB,
      rendahMax: 60,
      sedangMax: 85,
      glarePct: kanalBRoi.glarePct,
    );

    final cSample = kanalCRoi ?? const RoiSample(rgb: [68, 174, 106], glarePct: 0, homogeneity: 95);
    final chC = _evalChannel(
      key: 'kanalC',
      label: 'pH Keringat',
      unit: 'pH',
      rawRgb: cSample.rgb,
      calRgb: applyColor(cSample.rgb),
      points: curves.kanalC,
      rendahMax: 5.5,
      sedangMax: 7.2,
      glarePct: cSample.glarePct,
    );

    // Klasifikasi Matriks Risiko Ganda 4 Kategori (Lampiran 5)
    final aH = chA.isHighMatrix;
    final bH = chB.isHighMatrix;
    late String riskCode, riskTitle, riskSummary;
    late List<String> recs;

    if (!aH && !bH) {
      riskCode = 'STABIL';
      riskTitle = 'Kondisi Fisiologis Stabil';
      riskSummary = 'Kanal A (kortisol), Kanal C (pH keringat ${chC.value}), dan Kanal B (Cl⁻) berada pada rentang normal.';
      recs = [
        'Pertahankan istirahat cukup (7–8 jam) dan manajemen stres harian.',
        'Jaga hidrasi air putih yang seimbang sepanjang hari.',
        'Batasi konsumsi garam berlebih dan camilan gurih/berminyak.',
      ];
    } else if (aH && !bH) {
      riskCode = 'BURNOUT';
      riskTitle = 'Indikasi Burnout / Stres Akut';
      riskSummary = 'Kanal A bergeser kuat ke magenta (kortisol tinggi), Kanal C pH ${chC.value} (${chC.level}), Kanal B (Cl⁻) normal.';
      recs = [
        'Disarankan istirahat cukup, jeda pemulihan, dan manajemen stres.',
        'Kurangi konsumsi kafein sementara waktu.',
        'Isi kuesioner PSS-10 pada tab Info & Lab sebagai pembanding tren.',
      ];
    } else if (!aH && bH) {
      riskCode = 'HIPERTENSI';
      riskTitle = 'Waspada Klorida (Cl⁻) Tinggi / Risiko Hipertensi';
      riskSummary = 'Kanal B bergeser ke merah bata/ungu (Cl⁻ tinggi), Kanal A (kortisol) normal, Kanal C pH ${chC.value} (${chC.level}).';
      recs = [
        'Kurangi konsumsi garam harian dan makanan tinggi natrium.',
        'Lakukan pemeriksaan tekanan darah dengan tensimeter digital standar.',
        'Tingkatkan asupan air putih untuk keseimbangan elektrolit.',
      ];
    } else {
      riskCode = 'GANDA';
      riskTitle = 'Zona Risiko Ganda (Stress-Induced Hypertension)';
      riskSummary = 'Kanal A (kortisol) dan Kanal B (Cl⁻) tinggi simultan; Kanal C pH ${chC.value} (${chC.level}).';
      recs = [
        'Prioritaskan istirahat segera, hidrasi cukup, serta kurangi garam & kafein.',
        'Cek tekanan darah menggunakan tensimeter digital terkalibrasi.',
        'Disarankan rujukan pemeriksaan tekanan darah / konseling ke fasilitas kesehatan.',
      ];
    }

    final warnings = <String>[];
    if (dEAfter > 5.5) {
      warnings.add('Error kalibrasi warna cukup tinggi (ΔE₀₀ = $dEAfter). Pastikan posisi bingkai pas.');
    }
    if (chA.curveDeltaE > 14 || chB.curveDeltaE > 14 || chC.curveDeltaE > 14) {
      warnings.add('Salah satu warna dari 3 zona jauh dari lintasan reaksi kimia. Periksa pencahayaan & area ROI.');
    }
    if (chA.glarePct > 12 || chB.glarePct > 12 || chC.glarePct > 12) {
      warnings.add('Terdeteksi pantulan silau pada film poliuretan L5. Miringkan HP sedikit.');
    }
    if (!curves.isLabCalibrated) {
      warnings.add('Menggunakan kurva baseline teoretis pra-lab ISO 3160-2.');
    }

    final calScore = _clamp(100 - math.max(0, dEAfter - 1) * 7, 25, 100);
    final fitScore = (_clamp(100 - math.max(0, chA.curveDeltaE - 1.5) * 4.2, 0, 100) +
            _clamp(100 - math.max(0, chB.curveDeltaE - 1.5) * 4.2, 0, 100) +
            _clamp(100 - math.max(0, chC.curveDeltaE - 1.5) * 4.2, 0, 100)) /
        3;
    final maxGlare = math.max(chA.glarePct, math.max(chB.glarePct, chC.glarePct));
    final conf = _clamp(calScore * 0.45 + fitScore * 0.55 - maxGlare, 15, 99).round();

    final summary =
        'Koreksi $mode mendeteksi "$lightingLabel" dan menurunkan error warna ΔE₀₀ dari $dEBefore menjadi $dEAfter. '
        'Kanal A (${chA.hex}) terbaca ${chA.value} (${chA.level}); '
        'Kanal B (${chB.hex}) terbaca ${chB.value} mM (${chB.level}); '
        'Kanal C pH (${chC.hex}) terbaca pH ${chC.value} (${chC.level}). '
        'Klasifikasi: $riskTitle.';

    // Konteks Fisiologis (Jam Sirkadian, Durasi Tidur, Olahraga)
    final hr = scanHour ?? DateTime.now().hour;
    final contextNotes = <String>[];
    if (hr >= 5 && hr <= 9) {
      contextNotes.add('Jam $hr:00 (pagi): kortisol alami lebih tinggi (ritme sirkadian).');
    }
    if (sleepLevel == 'low') {
      contextNotes.add('Tidur < 5 jam dapat memicu kenaikan kortisol & kelelahan akut.');
    }
    if (recentExercise) {
      contextNotes.add('Baru berolahraga (< 60 mnt): kadar Cl⁻ keringat berfluktuasi akibat aktivitas fisik.');
    }
    if (chC.value < 5.2) {
      contextNotes.add('Kanal C pH keringat asam (pH ${chC.value}): cek potensi interferensi pH terhadap pembacaan Cl⁻ (Kanal B).');
    } else if (chC.value > 7.2) {
      contextNotes.add('Kanal C pH keringat basa (pH ${chC.value}): dapat memengaruhi indikator kimia Cl⁻ pada Kanal B (perlu verifikasi lab).');
    }

    // Quality Gate (stop-flow L5 + cahaya gelap + confidence rendah)
    var gateStatus = 'READY';
    var gateLabel = 'Kualitas Optimal';
    var gateMsg = 'Pencahayaan seimbang dan ketiga zona warna terdeteksi jelas.';
    final gateTips = <String>[];

    if (!stopFlowOk) {
      gateStatus = 'BLOCKED';
      gateLabel = 'Tunggu Indikator Stop-Flow L5';
      gateMsg = 'Indikator stop-flow L5 belum terisi merata (pad ≤ 60 μL). Pemindaian terlalu dini berisiko menghasilkan status "Normal" palsu.';
      gateTips.addAll([
        'Tunggu hingga ketiga zona Ø 5 mm terisi merata (maksimal ≤ 15 menit).',
        'Aktifkan toggle "Stop-Flow OK" lalu pindai ulang.',
      ]);
    } else if (rawWhiteLum < 68 || (dEAfter > 10 && rawWhiteLum < 100)) {
      gateStatus = 'BLOCKED';
      gateLabel = 'Cahaya Terlalu Gelap — Ulangi Foto';
      gateMsg = 'Luminansi strip putih hanya $rawWhiteLum/255 (ΔE₀₀ = $dEAfter). Hasil disembunyikan agar tidak salah baca.';
      gateTips.addAll([
        'Pindah ke dekat jendela atau area terang merata.',
        'Aktifkan tombol senter HP dengan sudut miring 10–15°.',
        'Pastikan strip referensi mini matte berada di samping patch.',
      ]);
    } else if (conf < 55) {
      gateStatus = 'BLOCKED';
      gateLabel = 'Ulangi Foto — Pembacaan Belum Valid';
      gateMsg = 'Tingkat keyakinan rendah ($conf%, ΔE₀₀ = $dEAfter). Aplikasi tidak memaksa masuk ke kategori risiko.';
      gateTips.addAll([
        'Pastikan patch & strip mini matte masuk dalam bingkai sudut hijau.',
        'Kurangi pantulan kilap film L5 dan pastikan foto fokus tajam.',
      ]);
    } else if (dEAfter > 6.5 || maxGlare > 16 || rawWhiteLum < 110) {
      gateStatus = 'WARNING';
      gateLabel = 'Perlu Perhatian Pencahayaan';
      gateMsg = 'Hasil tetap ditampilkan, namun akurasi dapat ditingkatkan.';
      if (rawWhiteLum < 110) gateTips.add('Cahaya redup ($rawWhiteLum/255) — Low-Light Boost ×${exposureGain.toStringAsFixed(1)} aktif.');
      if (maxGlare > 16) gateTips.add('Silau film L5 (${maxGlare.toStringAsFixed(0)}%) — miringkan HP 10–15°.');
      if (dEAfter > 6.5) gateTips.add('Strip referensi kurang pas (ΔE₀₀ = $dEAfter).');
    }

    return ScanResult(
      id: 'CP-${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      reactionMinute: reactionMinute,
      isLabCalibrated: curves.isLabCalibrated,
      calibrationMode: mode,
      confidence: conf,
      deltaEBefore: dEBefore,
      deltaEAfter: dEAfter,
      exposureGain: double.parse(exposureGain.toStringAsFixed(2)),
      whiteLum: rawWhiteLum,
      qualityGateStatus: gateStatus,
      qualityGateLabel: gateLabel,
      qualityGateMessage: gateMsg,
      qualityGateTips: gateTips,
      stopFlowOk: stopFlowOk,
      contextNotes: contextNotes,
      lightingLabel: lightingLabel,
      warnings: warnings,
      kanalA: chA,
      kanalB: chB,
      kanalC: chC,
      riskCode: riskCode,
      riskTitle: riskTitle,
      riskSummary: riskSummary,
      recommendations: recs,
      aiSummary: summary,
    );
  }

  static ChannelResult _evalChannel({
    required String key,
    required String label,
    required String unit,
    required List<int> rawRgb,
    required List<int> calRgb,
    required List<CalibrationPoint> points,
    required double rendahMax,
    required double sedangMax,
    required double glarePct,
  }) {
    final lab = rgbToLab(calRgb);
    final hsv = rgbToHsv(calRgb);
    final sorted = [...points]..sort((a, b) => a.conc.compareTo(b.conc));

    CalibrationPoint nearest = sorted.first;
    double bestDE = double.infinity;
    double bestConc = sorted.first.conc;

    for (final pt in sorted) {
      final d = deltaE2000(lab, rgbToLab(pt.rgb));
      if (d < bestDE) {
        bestDE = d;
        nearest = pt;
        bestConc = pt.conc;
      }
    }

    for (var i = 0; i < sorted.length - 1; i++) {
      final p1 = sorted[i];
      final p2 = sorted[i + 1];
      final l1 = rgbToLab(p1.rgb);
      final l2 = rgbToLab(p2.rgb);
      final vx = l2.l - l1.l, vy = l2.a - l1.a, vz = l2.b - l1.b;
      final lenSq = vx * vx + vy * vy + vz * vz;
      if (lenSq < 1e-6) continue;
      final t = _clamp(((lab.l - l1.l) * vx + (lab.a - l1.a) * vy + (lab.b - l1.b) * vz) / lenSq);
      final proj = LabColor(l1.l + t * vx, l1.a + t * vy, l1.b + t * vz);
      final d = deltaE2000(lab, proj);
      if (d < bestDE) {
        bestDE = d;
        bestConc = p1.conc + t * (p2.conc - p1.conc);
      }
    }

    final val = double.parse(bestConc.toStringAsFixed(1));
    final level = key == 'kanalC'
        ? (val < 5.5 ? 'Asam' : (val > 7.2 ? 'Basa' : 'Normal'))
        : (val > sedangMax ? 'Tinggi' : (val > rendahMax ? 'Sedang' : 'Rendah'));
    final interp = key == 'kanalA'
        ? (level == 'Tinggi'
            ? 'Pergeseran kuat ke magenta (formazan): indikasi kortisol tinggi.'
            : level == 'Sedang'
                ? 'Transisi kuning–jingga menuju merah muda: stres sedang.'
                : 'Mendekati kuning pucat baseline BT–TMAH: normal.')
        : key == 'kanalC'
            ? (level == 'Asam'
                ? 'Warna kuning/kuning-hijau: keringat cenderung asam (pH < 5.5).'
                : level == 'Basa'
                    ? 'Warna biru: keringat cenderung basa (pH > 7.2).'
                    : 'Warna hijau: pH keringat berada pada rentang fisiologis normal.')
            : (level == 'Tinggi'
                ? 'Pergeseran menuju merah bata/ungu: indikasi klorida (Cl⁻) tinggi.'
                : level == 'Sedang'
                    ? 'Zona peralihan kuning-oranye: pantau asupan garam & Cl⁻.'
                    : 'Rentang biru/hijau-kebiruan: kadar Cl⁻ terkendali.');

    return ChannelResult(
      key: key,
      label: label,
      unit: unit,
      rawRgb: rawRgb,
      rgb: calRgb,
      hex: rgbToHex(calRgb),
      hsv: hsv,
      lab: lab,
      value: val,
      level: level,
      isHighMatrix: val > sedangMax,
      nearestLabel: nearest.label,
      curveDeltaE: double.parse(bestDE.toStringAsFixed(2)),
      glarePct: glarePct,
      interpretation: interp,
    );
  }

  /// Simulasi cepat untuk demo / uji tanpa patch fisik
  static ScanResult runDemoScenario(String scenarioId, String lightingId) {
    final baseMap = {
      'stabil': ([236, 212, 138], [56, 152, 158]),
      'burnout': ([198, 56, 128], [68, 156, 138]),
      'hipertensi': ([234, 204, 134], [176, 62, 68]),
      'ganda': ([174, 34, 112], [130, 48, 122]),
    };
    final gains = {
      'd65': ([1.0, 1.0, 1.0], [0, 0, 0]),
      'led_warm': ([1.18, 1.02, 0.72], [10, 4, -6]),
      'fluorescent': ([0.88, 1.12, 0.96], [-4, 8, 2]),
      'sun_cool': ([0.80, 0.94, 1.22], [-8, -2, 12]),
    };

    final pair = baseMap[scenarioId] ?? baseMap['ganda']!;
    final light = gains[lightingId] ?? gains['led_warm']!;
    List<int> tint(List<int> rgb) => List.generate(
          3,
          (i) => _clampByte(rgb[i] * light.$1[i] + light.$2[i]),
        );

    final measured = {
      for (final p in kReferencePatches)
        p.id: RoiSample(rgb: tint(p.rgb), glarePct: 1.5, homogeneity: 95),
    };
    return analyzeSamples(
      measuredPatches: measured,
      kanalARoi: RoiSample(rgb: tint(pair.$1), glarePct: 2.0, homogeneity: 92),
      kanalBRoi: RoiSample(rgb: tint(pair.$2), glarePct: 2.0, homogeneity: 92),
      kanalCRoi: RoiSample(rgb: tint([68, 174, 106]), glarePct: 1.5, homogeneity: 94), // Normal pH 6.5
      curves: CalibrationCurveSet.baseline,
      reactionMinute: 15,
    );
  }
}
