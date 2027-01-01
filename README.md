# CORTIS-PRESS (Flutter + Supabase)

Aplikasi mobile **iOS & Android** pendamping inovasi PKM-KC **CORTIS-PRESS** (*Dual-Channel Colorimetric Paper Patch for Burnout and Hypertension Risk Screening*).

## Fitur Utama
- **UI Simpel Material 3** (4 tab: `Beranda`, `Scan`, `Riwayat`, `Info & Lab`) dengan *progressive disclosure*: pengguna umum melihat ringkasan risiko yang jelas, peneliti/juri bisa membuka detail teknis **RGB / HSV / CIELAB / ΔE₀₀**.
- **Kontrol Kamera Akurat:** mendukung kunci *Exposure* & *Focus*, flash mati otomatis (mencegah silau film poliuretan L5), *guide frame* Y-channel + kartu warna 2×3, upload galeri, dan 4 mode demo.
- **Mesin AI Kolorimetri Dart** (`lib/services/color_ai_service.dart`): *trimmed-mean ROI*, **CCM Affine 3×4**, **CIEDE2000 (ΔE₀₀)**, dan klasifikasi **Matriks Risiko Ganda 4 Kategori** (Lampiran 5).
- **Supabase + Mode Offline:** tetap berjalan penuh secara lokal tanpa error jika kredensial Supabase belum diisi.

## Cara Menjalankan
1. Buat folder platform Android/iOS (sekali saja):
   ```bash
   cd C:\Users\ficoy\.gemini\antigravity\scratch\cortis_press_flutter
   flutter create --platforms=android,ios .
   flutter pub get
   ```
2. Jalankan mode offline (tanpa Supabase dulu):
   ```bash
   flutter run
   ```
3. Atau hubungkan ke **Supabase Gratis**:
   - Buat proyek gratis di https://supabase.com
   - Jalankan SQL di [`supabase/schema.sql`](./supabase/schema.sql) pada **SQL Editor**
   - Aktifkan **Anonymous Sign-Ins** di *Authentication → Providers*
   - Jalankan:
     ```bash
     flutter run --dart-define=SUPABASE_URL=https://PROYEK.supabase.co --dart-define=SUPABASE_ANON_KEY=KUNCI_ANON
     ```

## Build APK Android Gratis (Otomatis)
File workflow `.github/workflows/build_android_apk.yml` sudah siap. Saat proyek ini di-push ke GitHub, tab **Actions** otomatis membangun file `app-release.apk` siap pasang di HP Android.
