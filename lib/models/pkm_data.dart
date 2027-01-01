import 'package:flutter/material.dart';

/// Data ilmiah resmi inovasi PKM-KC CORTIS-PRESS
/// Sumber: Proposal PKM-KC & Lampiran 5 (Gambaran Teknologi CORTIS-PRESS)
class PkmData {
  static const String brand = 'CORTIS-PRESS';
  static const String fullName =
      'Dual-Channel Colorimetric Paper Patch for Burnout and Hypertension Risk Screening';
  static const String tagline =
      'Skrining dini non-invasif burnout & risiko hipertensi dari keringat berbasis AI kolorimetri.';
  static const String patchSize = '25 × 25 mm (~1,2 mm)';
  static const String sampleVolume = '≤ 60 μL';
  static const String reactionTime = '≤ 15 menit (menit ke-5, 10, 15)';
  static const String standardIso = 'ISO 3160-2';
  static const String disclaimer =
      'CORTIS-PRESS dirancang sebagai instrumen skrining dini preventif non-invasif, bukan sebagai pengganti alat diagnosis klinis tunggal di fasilitas kesehatan.';

  static const List<Map<String, String>> epidemiology = [
    {
      'value': '91,3%',
      'label': 'Konsumsi Kafein',
      'sub': 'Penduduk Indonesia / bulan',
      'source': 'SKI 2023',
    },
    {
      'value': '17,4%',
      'label': 'Makanan Asin',
      'sub': 'Tinggi natrium (11% berminyak)',
      'source': 'SKI 2023',
    },
    {
      'value': '33%',
      'label': 'Hipertensi Global',
      'sub': '~1,4 miliar jiwa (terkendali 23%)',
      'source': 'WHO 2025',
    },
    {
      'value': '43%',
      'label': 'Hipertensi Indonesia',
      'sub': '~61,5 juta jiwa (terkendali 5%)',
      'source': 'WHO 2025',
    },
  ];

  static const List<Map<String, dynamic>> fiveLayers = [
    {
      'id': 'L5',
      'name': 'Jendela Baca',
      'material': 'Film poliuretan transparan + zona penyerap sisa',
      'func': 'Melindungi kedua zona dengan indikator stop-flow agar difoto bersama kartu warna.',
      'color': Color(0xFF88C9C4),
    },
    {
      'id': 'L4',
      'name': 'Zona Reaksi (3 Kanal)',
      'material': 'Kertas saring 3 titik reaksi Ø 5 mm (pengembangan Trident dari desain awal 2 titik)',
      'func': 'Kanal A: Kortisol (BT–TMAH, kuning → magenta). Kanal C: pH terpisah (bromothymol blue, kuning/hijau/biru, pH 4,5–8,0). Kanal B: Cl⁻ (klorida bebas merkuri, biru/kuning → merah bata/ungu).',
      'color': Color(0xFFC82B78),
    },
    {
      'id': 'L3',
      'name': 'Penghalang Hidrofobik',
      'material': 'Kertas berpola lilin parafin cabang Y simetris',
      'func': 'Dipanaskan 100–120 °C selama 2 menit; mencegah backflow & kontaminasi silang.',
      'color': Color(0xFF465C71),
    },
    {
      'id': 'L2',
      'name': 'Pad Pengumpul',
      'material': 'Kertas saring Whatman Grade 1 (Ø 14 mm)',
      'func': 'Menampung keringat (≤ 60 μL) sebelum mengalir kapiler ke saluran Y.',
      'color': Color(0xFFB8D8E8),
    },
    {
      'id': 'L1',
      'name': 'Antarmuka Kulit',
      'material': 'Perekat medis hipoalergenik berlubang Ø 14 mm',
      'func': 'Nyaman ditempel di lengan bawah bagian dalam atau punggung atas.',
      'color': Color(0xFFD9B99B),
    },
  ];

  static const List<Map<String, String>> comparisonRows = [
    {
      'param': 'Target Deteksi',
      'lab': 'Kortisol darah/saliva/urin',
      'tensi': 'Tekanan darah & nadi',
      'sensor': 'Ion elektrolit keringat',
      'cortis': 'Kortisol, pH & Cl⁻ sekaligus',
    },
    {
      'param': 'Pengambilan Sampel',
      'lab': 'Invasif / semi-invasif',
      'tensi': 'Non-invasif',
      'sensor': 'Non-invasif',
      'cortis': 'Non-invasif (patch tempel)',
    },
    {
      'param': 'Daya',
      'lab': 'Listrik AC besar',
      'tensi': 'Baterai',
      'sensor': 'Baterai koin / isi ulang',
      'cortis': 'Tanpa baterai (kapiler kertas)',
    },
    {
      'param': 'Waktu Baca',
      'lab': 'Lama (tunggu lab)',
      'tensi': 'Cepat (snapshot saja)',
      'sensor': 'Perlu Wi-Fi/Bluetooth',
      'cortis': 'Cepat (≤ 15 mnt) di aplikasi',
    },
    {
      'param': 'Lingkungan & Biaya',
      'lab': 'Mahal, sampah medis',
      'tensi': 'Cukup mahal, e-waste',
      'sensor': 'Mahal, baterai & e-waste',
      'cortis': 'Sangat murah, bebas merkuri & e-waste',
    },
  ];

  static const List<Map<String, dynamic>> pss10Items = [
    {'id': 1, 'text': 'Merasa kesal karena sesuatu terjadi secara tak terduga?', 'rev': false},
    {'id': 2, 'text': 'Merasa tidak mampu mengendalikan hal penting dalam hidup?', 'rev': false},
    {'id': 3, 'text': 'Merasa gugup dan tertekan?', 'rev': false},
    {'id': 4, 'text': 'Yakin dengan kemampuan menangani masalah pribadi?', 'rev': true},
    {'id': 5, 'text': 'Merasa segala sesuatu berjalan sesuai keinginan?', 'rev': true},
    {'id': 6, 'text': 'Tidak mampu mengatasi semua hal yang harus dilakukan?', 'rev': false},
    {'id': 7, 'text': 'Mampu mengendalikan hal yang menjengkelkan?', 'rev': true},
    {'id': 8, 'text': 'Merasa berada di puncak kendali atas keadaan?', 'rev': true},
    {'id': 9, 'text': 'Marah karena hal di luar kendali Anda?', 'rev': false},
    {'id': 10, 'text': 'Merasa kesulitan menumpuk terlalu tinggi?', 'rev': false},
  ];
}

/// 6-Patch Kartu Referensi Warna standar (2×3)
class ReferencePatch {
  final String id;
  final String name;
  final String hex;
  final List<int> rgb;
  final int row;
  final int col;

  const ReferencePatch({
    required this.id,
    required this.name,
    required this.hex,
    required this.rgb,
    required this.row,
    required this.col,
  });
}

const List<ReferencePatch> kReferencePatches = [
  ReferencePatch(id: 'W', name: 'Putih Netral', hex: '#F2F2F0', rgb: [242, 242, 240], row: 0, col: 0),
  ReferencePatch(id: 'G', name: 'Abu-abu 50%', hex: '#808080', rgb: [128, 128, 128], row: 0, col: 1),
  ReferencePatch(id: 'K', name: 'Hitam Matte', hex: '#262626', rgb: [38, 38, 38], row: 0, col: 2),
  ReferencePatch(id: 'Y', name: 'Kuning Standar', hex: '#E5C935', rgb: [229, 201, 53], row: 1, col: 0),
  ReferencePatch(id: 'M', name: 'Magenta Formazan', hex: '#C82B78', rgb: [200, 43, 120], row: 1, col: 1),
  ReferencePatch(id: 'B', name: 'Biru Indikator', hex: '#1F78B4', rgb: [31, 120, 180], row: 1, col: 2),
];

/// Titik kalibrasi standar
class CalibrationPoint {
  final double conc;
  final String label;
  final List<int> rgb;

  const CalibrationPoint({required this.conc, required this.label, required this.rgb});

  Map<String, dynamic> toJson() => {'conc': conc, 'label': label, 'rgb': rgb};
  factory CalibrationPoint.fromJson(Map<String, dynamic> j) => CalibrationPoint(
        conc: (j['conc'] as num).toDouble(),
        label: j['label'] as String,
        rgb: (j['rgb'] as List).map((e) => (e as num).round()).toList(),
      );
}

class CalibrationCurveSet {
  final bool isLabCalibrated;
  final int minutePoint;
  final List<CalibrationPoint> kanalA;
  final List<CalibrationPoint> kanalB;
  final List<CalibrationPoint> kanalC; // Kanal C terpisah: pH keringat (4.5 - 8.0)

  const CalibrationCurveSet({
    required this.isLabCalibrated,
    required this.minutePoint,
    required this.kanalA,
    required this.kanalB,
    required this.kanalC,
  });

  static const CalibrationCurveSet baseline = CalibrationCurveSet(
    isLabCalibrated: false,
    minutePoint: 15,
    kanalA: [
      CalibrationPoint(conc: 0, label: 'Blanko (0)', rgb: [240, 228, 152]),
      CalibrationPoint(conc: 15, label: 'Rendah (15)', rgb: [236, 206, 134]),
      CalibrationPoint(conc: 35, label: 'Batas Normal (35)', rgb: [228, 166, 124]),
      CalibrationPoint(conc: 55, label: 'Sedang (55)', rgb: [220, 114, 132]),
      CalibrationPoint(conc: 75, label: 'Tinggi (75)', rgb: [204, 62, 132]),
      CalibrationPoint(conc: 100, label: 'Sangat Tinggi (100)', rgb: [168, 28, 108]),
    ],
    kanalB: [
      CalibrationPoint(conc: 20, label: '20 mM', rgb: [44, 148, 178]),
      CalibrationPoint(conc: 40, label: '40 mM', rgb: [82, 160, 132]),
      CalibrationPoint(conc: 60, label: '60 mM', rgb: [184, 152, 74]),
      CalibrationPoint(conc: 80, label: '80 mM', rgb: [198, 102, 58]),
      CalibrationPoint(conc: 100, label: '100 mM', rgb: [176, 62, 68]),
      CalibrationPoint(conc: 120, label: '120 mM', rgb: [122, 46, 128]),
    ],
    // Bromothymol blue: Kuning (Asam pH 4.5-5.5) -> Hijau (Normal pH 6.0-6.8) -> Biru (Basa pH 7.2-8.0)
    kanalC: [
      CalibrationPoint(conc: 4.5, label: 'pH 4.5 (Asam)', rgb: [235, 208, 48]),
      CalibrationPoint(conc: 5.5, label: 'pH 5.5 (Asam Ringan)', rgb: [188, 208, 62]),
      CalibrationPoint(conc: 6.5, label: 'pH 6.5 (Normal)', rgb: [68, 174, 106]),
      CalibrationPoint(conc: 7.2, label: 'pH 7.2 (Netral-Basa)', rgb: [48, 150, 164]),
      CalibrationPoint(conc: 8.0, label: 'pH 8.0 (Basa)', rgb: [42, 106, 198]),
    ],
  );
}
