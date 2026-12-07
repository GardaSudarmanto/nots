# 10 — Keamanan, Privasi & Kepatuhan

> Dokumen ini adalah daftar periksa teknis-operasional, **bukan nasihat hukum**. Semua butir hukum perlu dikonfirmasi notaris/konsultan (sesuai BP Bab 5.3).

## 1. Data yang dikumpulkan (inventaris — dasar Kebijakan Privasi & Play Data Safety)

| Data | Tujuan | Disimpan di | Retensi | Dibagikan ke |
|------|--------|-------------|---------|--------------|
| Nama, email, foto profil Google | akun | Firebase Auth, Firestore | sampai akun dihapus | — |
| Teks yang ditempel/dibagikan | ekstraksi tugas | Firestore `captures` | sampai dihapus pengguna/akun | Penyedia AI (pemrosesan saja) |
| Rekaman suara | ekstraksi | Storage | **≤ 30 hari** (FR-41) | Penyedia AI |
| Foto | ekstraksi | Storage | **≤ 30 hari** | Penyedia AI |
| Tugas & pengingat | fungsi inti | Firestore | sampai dihapus | — |
| Token FCM, versi app, merek ponsel | notifikasi, dukungan | Firestore | sampai akun dihapus | — |
| Event analitik (anonim/pseudonim) | perbaikan produk | GA4 | 14 bulan | Google |
| Laporan crash | stabilitas | Crashlytics | 90 hari | Google |
| Koreksi hasil AI (opsional) | perbaikan prompt | Firestore `feedback` | 12 bulan | — |

**Tidak dikumpulkan:** kontak, lokasi, isi chat yang tidak dibagikan, data pembayaran (diproses Google Play).

## 2. UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi (PDP) — checklist

- [ ] **Dasar pemrosesan:** persetujuan eksplisit saat onboarding (centang + tautan kebijakan), simpan `consents.privacyVersion` & `acceptedAt`.
- [ ] **Minimisasi:** hanya data di tabel §1; media dihapus otomatis.
- [ ] **Hak subjek data:** akses/ekspor (FR-44), koreksi (edit tugas), hapus (FR-40), tarik persetujuan (opsi `aiImprovement`).
- [ ] **Perjanjian pemrosesan data** dengan penyedia cloud & AI (terima DPA standar Google Cloud / penyedia AI).
- [ ] **Transfer lintas negara:** catat bila penyedia AI memproses di luar Indonesia; sebutkan di kebijakan privasi.
- [ ] **Notifikasi kebocoran:** prosedur insiden (§5) — pemberitahuan tertulis ke subjek data dan lembaga paling lambat 3×24 jam sejak diketahui *(verifikasi ketentuan terbaru)*.
- [ ] Data anak: aplikasi untuk mahasiswa; nyatakan usia minimum di Syarat & Ketentuan *(putuskan: 17+ atau 18+)*.

## 3. Penyelenggara Sistem Elektronik (PSE) Lingkup Privat

- [ ] Daftar PSE lingkup privat lewat OSS setelah NIB terbit (BP Tabel 23), **sebelum rilis publik**.
- [ ] Siapkan: deskripsi layanan, URL, jumlah pengguna, lokasi data, kontak.

## 4. Kebijakan toko aplikasi

| Item | Kapan | Catatan |
|------|-------|---------|
| Akun Google Play Console (organisasi) | Sprint 1 | Akun organisasi butuh D-U-N-S number — urus lebih awal; akun pribadi baru wajib closed testing min. 12 penguji selama 14 hari sebelum produksi *(cek aturan terbaru)* |
| Kebijakan Privasi URL | sebelum closed testing | hosting di situs NOTS |
| Formulir **Data Safety** | sebelum closed testing | isi berdasarkan tabel §1 |
| Izin sensitif: `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM` | sebelum closed testing | deklarasi alasan; exact alarm lihat dok 13 D-05 |
| Kebijakan konten AI generatif | sebelum produksi | sediakan cara melaporkan output bermasalah (tombol "Hasil AI salah?") |
| Penghapusan akun di dalam app **dan** via web | sebelum produksi | Google Play mewajibkan URL web untuk permintaan hapus akun |
| App Store: Sign in with Apple | sebelum rilis iOS | wajib bila menawarkan login Google (Guideline 4.8) kecuali pengecualian |
| App Store: privacy nutrition label | sebelum rilis iOS | |

## 5. Keamanan teknis

| Area | Kontrol |
|------|---------|
| Akses data | Security Rules per-uid (dok 05), diuji otomatis |
| Penyalahgunaan API | App Check wajib, rate limit per uid, kuota server-side |
| Rahasia | Kunci AI di Secret Manager; tidak ada kunci di repo (pakai `gitleaks` di CI) |
| Akses admin | Hanya 2 akun (CEO, CTO) di project prod; 2FA wajib; prinsip least privilege; tidak ada akses baca isi data pengguna kecuali tiket dukungan dengan izin |
| Log | Tanpa isi konten pengguna (NFR-24); uid di-hash di log |
| Dependensi | Dependabot/Renovate; review sebelum update mayor |
| Backup | Firestore scheduled export harian ke bucket terpisah, retensi 7 hari |
| Insiden | Runbook: deteksi → isolasi (cabut kunci, matikan fungsi via Remote Config kill-switch) → penilaian → notifikasi → post-mortem |

## 6. Dokumen hukum yang perlu disusun (anggaran BP Rp3,5 juta)

- [ ] Kebijakan Privasi (Bahasa Indonesia, ringkas + versi lengkap)
- [ ] Syarat & Ketentuan (termasuk disclaimer: pengguna bertanggung jawab memeriksa hasil AI)
- [ ] Ketentuan langganan & refund (mengikuti kebijakan Google Play)
- [ ] Perjanjian antar pendiri (termasuk kepemilikan **kode & HKI** → dialihkan ke CV)
- [ ] Pendaftaran merek "NOTS" (cek PDKI dulu — kemiripan nama)
- [ ] Perjanjian duta kampus (bila diberi insentif)
