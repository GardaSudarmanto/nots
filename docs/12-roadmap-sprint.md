# 12 — Roadmap & Sprint Plan

Mengikuti BP Tabel 12: **bulan 1–4** pendirian + MVP, **bulan 5** beta tertutup, **bulan 6** rilis publik Android, **bulan 7–12** iterasi + iOS. Sprint = 2 minggu. Kapasitas: CTO penuh waktu (±20–25 SP/sprint), CEO & Javed paruh waktu untuk desain, riset, legal, konten.

> ⚠️ **Penjajaran kalender:** BP menyebut kampanye peluncuran ideal di **Agustus–September** (mahasiswa baru). Jika bulan 1 = Maret 2027, maka rilis publik (bulan 6) = Agustus 2027 — pas. Jika mulai Januari, rilis jatuh di Juni (libur semester). Lihat D-01 di dok 13.

## 0. Sprint 0 (minggu −2 s.d. 0) — Persiapan, tanpa kode produk

| Item | PIC |
|------|-----|
| Review & sahkan dokumen ini, putuskan butir di dok 13 | Semua |
| Buat 3 project Firebase (dev/staging/prod) di `asia-southeast2`, billing + alert anggaran | CTO |
| Repo monorepo, branch protection, CI kosong, issue tracker (GitHub Projects) | CTO |
| Daftar Google Play Console (+ D-U-N-S bila akun organisasi) | CEO |
| Mulai pengurusan CV, NIB, NPWP (5–10 hari kerja) | CEO |
| Kumpulkan 150 sampel pesan/foto/suara untuk set evaluasi AI (dengan izin) | Javed + CTO |
| Finalkan Figma + token desain | Javed |

## 1. Rencana sprint MVP

| Sprint | Minggu | Tujuan sprint | Item utama | Demo di akhir sprint |
|--------|--------|---------------|------------|----------------------|
| **S1** | 1–2 | Fondasi | Proyek Flutter (flavors, Riverpod, go_router, tema dari token), Firebase init, login Google (US-1.1), `onUserCreate`, Security Rules v1 + test, CI (lint, test, build) | Login → layar kosong Daftar di HP nyata |
| **S2** | 3–4 | Data & daftar | Model Task, repository Firestore offline, Daftar + filter + kartu (US-4.1), buat manual (US-2.5), detail/edit/hapus/selesai (US-4.3) | Bikin tugas manual, muncul di daftar, offline OK |
| **S3** | 5–6 | Notifikasi | `ReminderScheduler` + rekonsiliasi, notifikasi lokal, aksi Snooze/Selesai (US-5.1/5.2), pre-prompt izin (US-1.2), boot/tz handling | Pengingat berbunyi saat HP di mode pesawat & setelah restart |
| **S4** | 7–8 | AI teks | `extractTasks` (teks), adaptor AI, prompt v1, skema zod, normalisasi tanggal, kuota atomik, App Check; **runner evaluasi** + baseline akurasi | Tempel teks → JSON usulan; laporan eval v1 |
| **S5** | 9–10 | Konfirmasi end-to-end | Layar Tangkap Teks (US-2.1), AI menganalisis, **Tinjau Hasil** (US-3.1–3.4), Setujui → jadwal; iterasi prompt sampai akurasi ≥ 85% | Alur lengkap teks < 30 dtk |
| **S6** | 11–12 | Share + Foto | Share intent teks & gambar (US-2.4), Tangkap Foto (US-2.3) + kompres + upload + OCR pratinjau | Teruskan dari WhatsApp → pengingat |
| **S7** | 13–14 | Suara + kuota UI | Tangkap Suara (US-2.2), indikator kuota & kuota habis (US-6.1), pencarian (US-4.2), `purgeExpiredMedia` | Rekam suara → pengingat; kuota ke-31 ditolak |
| **S8** | 15–16 | Pengaturan, kepatuhan, polish | Pengaturan, hapus akun (US-1.4), ekspor data, panduan baterai (US-1.3), analitik event (dok 11), Crashlytics, landing page + Kebijakan Privasi (US-W.1/W.2), golden tests, **akurasi ≥ 90%** | Rilis ke closed testing (staging) |
| **S9** | 17–18 | **Beta tertutup** (bulan 5) | Onboarding ±300 penguji, uji kebergunaan 8–10 orang, matriks perangkat notifikasi, "Hasil AI salah?" (US-7.1), perbaikan bug | Laporan SUS & temuan |
| **S10** | 19–20 | Hardening beta | Perbaiki temuan prioritas, iterasi prompt dari data koreksi, survei (US-7.2), ASO (judul "NOTS: Pengingat Tugas AI", screenshot) | Kriteria keluar beta (dok 09 §5) terpenuhi |
| **S11** | 21–22 | **Rilis publik Android** (bulan 6) | Rilis bertahap 10% → 50% → 100%, pemantauan crash & biaya, kampanye duta kampus | 1.500 pengguna terdaftar (target) |
| **S12** | 23–24 | Stabilisasi + persiapan Pro | Play Billing (US-6.2), `verifyPurchase`, RTDN, paywall saat kuota habis, uji A/B harga (Remote Config) | Pro bisa dibeli di internal track |

## 2. Milestone & gerbang

| Milestone | Waktu | Gerbang (harus terpenuhi) |
|-----------|-------|---------------------------|
| M0 Kickoff | akhir Sprint 0 | dok 13 diputuskan; project Firebase & Play Console siap |
| M1 Pengingat andal | akhir S3 | NFR-10 lulus di 2 perangkat uji |
| M2 AI baseline | akhir S4 | eval berjalan otomatis; biaya/ekstraksi ≤ Rp5 |
| M3 Feature complete MVP | akhir S8 | semua US **Must** selesai; akurasi ≥ 90%; privasi & Data Safety siap; CV & NIB terbit |
| M4 Beta selesai | akhir S10 | SUS ≥ 68; crash-free ≥ 99,5%; 0 bug P0/P1 |
| M5 Rilis publik | S11 | PSE terdaftar; kebijakan online |

## 3. Bulan 7–12 (garis besar)

| Bulan | Fokus |
|-------|-------|
| 7 | Pro live, program undang teman (1 bulan Pro gratis), iterasi retensi |
| 8–9 | **iOS** (share extension, Sign in with Apple, App Store review) |
| 10 | Kampanye UTS; widget layar utama *(tarik dari Fase 2 bila data mendukung)* |
| 11–12 | Rilis iOS publik, kampanye UAS; persiapan Fase 2 (sinkron kalender, rekomendasi waktu adaptif); target 10.000 pengguna |

## 4. Definition of Done (per user story)

- [ ] Kriteria terima di dok 02 terpenuhi & didemokan di perangkat nyata
- [ ] Unit/widget test ditulis; CI hijau
- [ ] Teks UI sesuai microcopy (dok 08); aksesibilitas dasar dicek
- [ ] Event analitik terkait terpasang (dok 11)
- [ ] Tidak ada isi data pengguna di log
- [ ] Bila menyentuh AI: eval tidak regresi
- [ ] Dokumen terkait diperbarui bila perilaku berubah

## 5. Ritme kerja tim

| Rutinitas | Waktu |
|-----------|-------|
| Sprint planning | Senin awal sprint, 45 mnt |
| Sinkron singkat | Senin/Rabu/Jumat, 15 mnt (async di grup bila sibuk kuliah) |
| Demo + retro | Jumat akhir sprint, 45 mnt |
| Review biaya & KPI | mingguan (mulai beta) |

## 6. Anggaran teknis tahun 1 (dari BP Tabel 25, porsi teknis)

| Pos | Rp |
|-----|----|
| Ponsel uji (2) | 5.000.000 |
| Akun Google Play + Apple Developer | 2.060.000 |
| Domain, hosting, surel | 1.500.000 |
| Perangkat lunak desain | 2.000.000 |
| AI & cloud (bln 1–12) | dalam modal kerja; plafon alert Rp2 juta/bln |
