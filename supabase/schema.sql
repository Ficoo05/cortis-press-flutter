-- =====================================================================
-- CORTIS-PRESS — Skema Database & Storage Supabase (PKM-KC)
-- Jalankan SQL ini di Supabase Dashboard -> SQL Editor -> New Query
-- =====================================================================

-- 1. Tabel Kurva Kalibrasi Laboratorium ISO 3160-2 (menit ke-5, 10, 15)
create table if not exists public.calibration_curves (
  id uuid primary key default gen_random_uuid(),
  version text not null default '1.0-iso3160-2',
  minute_point int not null check (minute_point in (5, 10, 15)),
  is_active boolean not null default false,
  is_lab_calibrated boolean not null default false,
  kanal_a_points jsonb not null,
  kanal_b_points jsonb not null,
  notes text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 2. Tabel Riwayat Pemindaian Patch (Anonim / Pengguna)
create table if not exists public.scans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  volunteer_code text,
  reaction_minute int not null default 15,
  calibration_mode text not null default 'ccm-3x4',
  is_lab_calibrated boolean not null default false,
  confidence int not null check (confidence between 0 and 100),

  -- Metrik Kalibrasi Warna (ΔE00 CIEDE2000)
  delta_e_before numeric(6,2) not null,
  delta_e_after numeric(6,2) not null,
  lighting_label text not null,

  -- Kanal A (Kortisol / BT-TMAH)
  kanal_a_value numeric(6,2) not null,
  kanal_a_level text not null check (kanal_a_level in ('Rendah', 'Sedang', 'Tinggi')),
  kanal_a_hex text not null,
  kanal_a_rgb jsonb not null,
  kanal_a_hsv jsonb not null,
  kanal_a_lab jsonb not null,
  kanal_a_delta_e numeric(6,2) not null,

  -- Kanal B (Na+/Cl- & pH Bebas Merkuri)
  kanal_b_value numeric(6,2) not null,
  kanal_b_level text not null check (kanal_b_level in ('Rendah', 'Sedang', 'Tinggi')),
  kanal_b_hex text not null,
  kanal_b_rgb jsonb not null,
  kanal_b_hsv jsonb not null,
  kanal_b_lab jsonb not null,
  kanal_b_delta_e numeric(6,2) not null,

  -- Matriks Risiko Ganda 4 Kategori (Lampiran 5)
  risk_code text not null check (risk_code in ('STABIL', 'BURNOUT', 'HIPERTENSI', 'GANDA')),
  risk_title text not null,

  image_path text,
  ai_summary text,
  created_at timestamptz not null default now()
);

-- 3. Tabel Validasi Relawan Terbatas (BAB 3.6: PSS-10 & Tensimeter Digital)
create table if not exists public.validation_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  scan_id uuid references public.scans(id) on delete set null,
  volunteer_code text not null,
  patch_site text not null default 'Lengan bawah bagian dalam',
  consent_confirmed boolean not null check (consent_confirmed = true),

  kanal_a_value numeric(6,2) not null,
  kanal_b_value numeric(6,2) not null,
  pss10_score int not null check (pss10_score between 0 and 40),
  systolic_mmhg int not null check (systolic_mmhg between 60 and 260),
  diastolic_mmhg int not null check (diastolic_mmhg between 30 and 160),
  heart_rate_bpm int,
  comfort_rating int not null check (comfort_rating between 1 and 5),
  notes text,
  created_at timestamptz not null default now()
);

-- Indeks untuk query cepat
create index if not exists idx_scans_created_at on public.scans (created_at desc);
create index if not exists idx_scans_user_id on public.scans (user_id);
create index if not exists idx_validation_created_at on public.validation_records (created_at desc);

-- =====================================================================
-- Row Level Security (RLS)
-- Gunakan Anonymous Auth di Supabase Dashboard -> Auth -> Providers
-- agar setiap pengguna hanya mengakses data miliknya sendiri.
-- =====================================================================
alter table public.calibration_curves enable row level security;
alter table public.scans enable row level security;
alter table public.validation_records enable row level security;

-- Kurva kalibrasi aktif boleh dibaca semua pengguna terautentikasi/anonim
create policy "Baca kurva kalibrasi"
  on public.calibration_curves for select
  using (true);

create policy "Simpan kurva oleh pemilik"
  on public.calibration_curves for insert
  with check (auth.uid() = created_by);

-- Data scan per pengguna (jika login/anonymous auth aktif)
create policy "Pengguna lihat scan sendiri"
  on public.scans for select
  using (auth.uid() = user_id);

create policy "Pengguna tambah scan sendiri"
  on public.scans for insert
  with check (auth.uid() = user_id);

create policy "Pengguna hapus scan sendiri"
  on public.scans for delete
  using (auth.uid() = user_id);

-- Validasi relawan per pengguna/peneliti
create policy "Pengguna lihat validasi sendiri"
  on public.validation_records for select
  using (auth.uid() = user_id);

create policy "Pengguna tambah validasi sendiri"
  on public.validation_records for insert
  with check (auth.uid() = user_id);

-- =====================================================================
-- Storage Bucket (opsional: simpan foto patch untuk audit warna lab)
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('patch-scans', 'patch-scans', false)
on conflict (id) do nothing;

create policy "Upload foto patch sendiri"
  on storage.objects for insert
  with check (
    bucket_id = 'patch-scans'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

create policy "Baca foto patch sendiri"
  on storage.objects for select
  using (
    bucket_id = 'patch-scans'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
