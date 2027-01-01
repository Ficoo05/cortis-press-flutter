import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/pkm_data.dart';
import 'color_ai_service.dart';

/// Konfigurasi Supabase lewat `--dart-define` saat build/run:
///   flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
/// Jika kosong, aplikasi otomatis berjalan dalam mode Offline Lokal (tanpa error!).
class AppSupabaseService {
  static const String _url = String.fromEnvironment('SUPABASE_URL');
  static const String _anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _historyKey = 'cortis_press_flutter_history_v1';
  static const String _validationKey = 'cortis_press_flutter_validation_v1';

  static bool get isConfigured => _url.isNotEmpty && _anonKey.isNotEmpty;
  static bool _initialized = false;

  static Future<void> init() async {
    if (!isConfigured || _initialized) return;
    await Supabase.initialize(url: _url, anonKey: _anonKey);
    _initialized = true;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) {
      await client.auth.signInAnonymously().catchError((_) => AuthResponse());
    }
  }

  static Future<List<Map<String, dynamic>>> loadScans() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    final local = raw != null
        ? (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];

    if (!isConfigured || !_initialized) return local;
    try {
      final rows = await Supabase.instance.client
          .from('scans')
          .select()
          .order('created_at', ascending: false)
          .limit(50);
      return List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      return local;
    }
  }

  static Future<String> saveScan(ScanResult result) async {
    final json = result.toJson();
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_historyKey);
    final list = existing != null ? (jsonDecode(existing) as List) : <dynamic>[];
    list.insert(0, json);
    await prefs.setString(_historyKey, jsonEncode(list.take(50).toList()));

    if (!isConfigured || !_initialized) return 'Tersimpan lokal (mode offline).';
    try {
      final uid = Supabase.instance.client.auth.currentUser?.id;
      await Supabase.instance.client.from('scans').insert({
        'user_id': uid,
        'reaction_minute': result.reactionMinute,
        'calibration_mode': result.calibrationMode,
        'is_lab_calibrated': result.isLabCalibrated,
        'confidence': result.confidence,
        'delta_e_before': result.deltaEBefore,
        'delta_e_after': result.deltaEAfter,
        'lighting_label': result.lightingLabel,
        'kanal_a_value': result.kanalA.value,
        'kanal_a_level': result.kanalA.level,
        'kanal_a_hex': result.kanalA.hex,
        'kanal_a_rgb': result.kanalA.rgb,
        'kanal_a_hsv': [result.kanalA.hsv.h, result.kanalA.hsv.s, result.kanalA.hsv.v],
        'kanal_a_lab': [result.kanalA.lab.l, result.kanalA.lab.a, result.kanalA.lab.b],
        'kanal_a_delta_e': result.kanalA.curveDeltaE,
        'kanal_b_value': result.kanalB.value,
        'kanal_b_level': result.kanalB.level,
        'kanal_b_hex': result.kanalB.hex,
        'kanal_b_rgb': result.kanalB.rgb,
        'kanal_b_hsv': [result.kanalB.hsv.h, result.kanalB.hsv.s, result.kanalB.hsv.v],
        'kanal_b_lab': [result.kanalB.lab.l, result.kanalB.lab.a, result.kanalB.lab.b],
        'kanal_b_delta_e': result.kanalB.curveDeltaE,
        'risk_code': result.riskCode,
        'risk_title': result.riskTitle,
        'ai_summary': result.aiSummary,
      });
      return 'Tersimpan di perangkat & Supabase!';
    } catch (_) {
      return 'Tersimpan lokal (sinkron Supabase gagal).';
    }
  }

  static Future<String> saveValidation({
    required String volunteerCode,
    required double kanalA,
    required double kanalB,
    required int pss10,
    required int systolic,
    required int diastolic,
    required int comfort,
  }) async {
    final record = {
      'volunteer_code': volunteerCode,
      'kanal_a_value': kanalA,
      'kanal_b_value': kanalB,
      'pss10_score': pss10,
      'systolic_mmhg': systolic,
      'diastolic_mmhg': diastolic,
      'comfort_rating': comfort,
      'consent_confirmed': true,
      'created_at': DateTime.now().toIso8601String(),
    };

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_validationKey);
    final list = existing != null ? (jsonDecode(existing) as List) : <dynamic>[];
    list.insert(0, record);
    await prefs.setString(_validationKey, jsonEncode(list));

    if (!isConfigured || !_initialized) return 'Data validasi disimpan lokal.';
    try {
      await Supabase.instance.client.from('validation_records').insert({
        ...record,
        'user_id': Supabase.instance.client.auth.currentUser?.id,
      });
      return 'Data validasi tersimpan ke Supabase!';
    } catch (_) {
      return 'Data validasi disimpan lokal (Supabase offline).';
    }
  }

  static CalibrationCurveSet getActiveCurves() => CalibrationCurveSet.baseline;
}
