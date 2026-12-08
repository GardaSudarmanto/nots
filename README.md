# NOTS

> **Kuliah jalan. Tenggat aman.** — aplikasi catatan & pengingat pintar berbasis AI untuk mahasiswa Indonesia.
> Tangkap (teks/suara/foto/WhatsApp) → AI mengusulkan tugas & tenggat → kamu konfirmasi → NOTS mengingatkan.

## Isi monorepo

| Folder | Isi | Stack |
|--------|-----|-------|
| [`app/`](app/) | Aplikasi seluler (Android dulu, iOS bulan 7–12) | Flutter 3.50, Riverpod, go_router |
| [`functions/`](functions/) | Backend serverless | Cloud Functions (TypeScript, Node 22) |
| [`firestore.rules`](firestore.rules), [`storage.rules`](storage.rules) | Aturan akses data | Firebase Security Rules |
| [`eval/`](eval/) | Set evaluasi AI ekstraksi | JSONL |
| [`web/`](web/) | Landing page, Kebijakan Privasi, Syarat, Hapus akun (statis, Firebase Hosting) | — |
| [`docs/`](docs/) | PRD, SRS, arsitektur, roadmap, dll. — **mulai baca dari [docs/README.md](docs/README.md)** | Markdown |
| [`scripts/`](scripts/) | Skrip bantu pengembangan | Bash |

## Mulai cepat (tanpa project Firebase — pakai emulator)

Prasyarat: Flutter 3.50.2, Node 22, Java 21, Android Studio/SDK.

```bash
cd functions && npm install && cd ..
```

```bash
scripts/dev-emulators.sh
```

Di terminal lain:

```bash
cd app && flutter run --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATOR=true
```

Tekan **"Masuk sebagai penguji (emulator)"** di layar Selamat Datang. UI emulator: http://localhost:4000

Panduan lengkap (project Firebase sungguhan, Google Sign-In, signing rilis): [docs/dev/setup.md](docs/dev/setup.md).

## Tes

| Perintah | Dari folder | Isi |
|----------|-------------|-----|
| `flutter analyze && flutter test` | `app/` | lint + unit + widget test |
| `npm run lint && npm run typecheck && npm test` | `functions/` | lint + unit test backend |
| `npm run test:emulator` | `functions/` | Security Rules + integrasi trigger (menyalakan emulator otomatis) |

CI (GitHub Actions) menjalankan semuanya di setiap PR: [.github/workflows](.github/workflows).

## Status

| Sprint | Status | Isi |
|--------|--------|-----|
| S1 Fondasi | ✅ | kerangka app, flavors, tema, login Google, `onUserCreate`, Security Rules v1 + test, CI |
| S2 Data & daftar | ✅ | model Task, repository Firestore offline-first, Daftar + filter (Hari ini/Besok/7 hari/Semua/Selesai), buat manual, detail/edit/hapus/selesai dengan Urungkan |
| S3 Notifikasi | ✅ (perlu uji di HP nyata) | `ReminderScheduler` + rekonsiliasi, notifikasi lokal terjadwal (UTC, tahan ganti zona waktu & reboot), tombol Tunda 1 jam / Selesai, pre-prompt izin, banner status izin, tombol uji di Pengaturan |
| S4 AI teks | ✅ (baseline model belum diukur) | `extractTasks` + `getQuota` (teks), adaptor AI (Gemini/Vertex + heuristik untuk emulator), prompt v1, skema zod, parser tanggal Indonesia, kuota atomik + rate limit, App Check, runner eval + gerbang regresi CI, klien Dart |
| S5 Konfirmasi | ✅ (akurasi prompt belum diukur) | layar Tangkap Teks → "AI menganalisis…" → Tinjau Hasil (edit, centang, Perlu dicek, pilihan pengingat) → Setujui dan jadwalkan; ekstrak ulang dengan captureId sama |
| S6 Share + Foto | ✅ (perlu uji di HP nyata) | "Bagikan ke NOTS" teks & gambar (Android), layar Dibagikan ke NOTS (login dulu lalu lanjut), Tangkap Foto (kompres ≤1600 px, OCR pratinjau ML Kit, "N tanggal terdeteksi"), ekstraksi foto multimodal di backend |
| S7 Suara + kuota | ✅ (perlu uji di HP nyata) | Tangkap Suara (rekam ≤ 2 menit, gelombang & durasi, transkrip AI bisa diedit, izin mikrofon), sisa kuota & kuota habis di tab Buat, Cari (judul/matkul/catatan/teks sumber), `purgeExpiredMedia` harian |
| S8 Pengaturan & kepatuhan | ✅ (akurasi ≥ 90% & closed testing menunggu kredensial) | hapus akun (2x konfirmasi) + `deleteAccount`, ekspor data + `exportData`, panduan baterai per merek, persetujuan kebijakan saat masuk, Privasi & data (statistik/crash, izin perbaikan AI), analitik event docs/11, Crashlytics, landing + Kebijakan Privasi + Syarat + Hapus akun, golden tests |
| S9 Beta tertutup | ⏭ berikutnya | onboarding penguji, uji kebergunaan, matriks perangkat notifikasi, "Hasil AI salah?" |

Catatan implementasi & penyimpangan dari dokumen: [docs/dev/sprint-log.md](docs/dev/sprint-log.md). Roadmap: [docs/12-roadmap-sprint.md](docs/12-roadmap-sprint.md).
