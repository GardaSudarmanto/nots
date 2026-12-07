# 04 — Arsitektur Teknis & Architecture Decision Records (ADR)

## 1. Gambaran sistem

```mermaid
flowchart LR
  subgraph Device["Perangkat pengguna (Flutter)"]
    UI[UI Flutter]
    Share[Share intent / Share extension]
    Rec[Perekam suara & kamera]
    LN[Notifikasi lokal<br/>flutter_local_notifications]
    Cache[(Firestore offline cache)]
  end

  subgraph Firebase["Firebase / GCP — asia-southeast2"]
    Auth[Firebase Auth]
    FS[(Cloud Firestore)]
    ST[(Cloud Storage<br/>captures/)]
    CF[Cloud Functions v2<br/>extractTasks, deleteAccount, ...]
    RC[Remote Config]
    AC[App Check]
    SM[Secret Manager]
    FCM[Cloud Messaging]
  end

  AI[(Penyedia AI<br/>model multimodal kelas ringan)]
  AIB[(Penyedia/model cadangan)]

  Share --> UI
  Rec --> UI
  UI -- login --> Auth
  UI <-- sync --> FS
  UI -- upload media --> ST
  UI -- callable + App Check --> CF
  CF --> AI
  CF -. fallback .-> AIB
  CF --> FS
  CF --> ST
  CF --> SM
  UI --> LN
  RC --> UI
  FCM -. sync antar-perangkat .-> UI
```

## 2. Lapisan & teknologi (sesuai BP Tabel 10, diperinci)

| Lapisan | Pilihan | Alasan |
|---------|---------|--------|
| Klien | **Flutter** (Dart 3), Android dulu, iOS bulan 7–12 | Satu basis kode; tim 1 dev |
| State mgmt | **Riverpod** | Testable, tanpa boilerplate berat |
| Navigasi | **go_router** | Deep link untuk share intent & notifikasi |
| Lokal | Firestore offline persistence + `shared_preferences` | Offline-first tanpa DB lokal kedua |
| Notifikasi | `flutter_local_notifications` + `timezone` | Berbunyi offline; aksi Snooze/Selesai |
| Share | `receive_sharing_intent` (atau setara terawat) | Terima teks & gambar dari WhatsApp |
| Audio | `record` (AAC) | Kecil, mono 16 kHz |
| Kamera/galeri | `image_picker` + `flutter_image_compress` | |
| OCR di perangkat *(opsional)* | `google_mlkit_text_recognition` | Pratinjau teks & sorot tanggal **sebelum** upload, gratis, cepat (lihat ADR-05) |
| Backend | **Firebase**: Auth, Firestore, Storage, Cloud Functions v2 (**TypeScript**, Node LTS) | Serverless, bayar sesuai pakai |
| AI | Model multimodal kelas ringan via API (mis. keluarga Gemini Flash/Flash-Lite lewat Vertex AI) di balik **adaptor** | Biaya rendah, dukung teks+audio+gambar, output JSON terstruktur |
| Konfigurasi | Firebase Remote Config | Ganti model, kuota, banner tanpa rilis |
| Observabilitas | Crashlytics, Performance Monitoring, Cloud Logging, GA4 (Firebase Analytics) | |
| Keamanan | App Check (Play Integrity / App Attest), Security Rules, Secret Manager | |
| Billing (pasca-beta) | Google Play Billing (`in_app_purchase`) + verifikasi server via Play Developer API; opsi RevenueCat | |
| Landing page | Situs statis (Astro atau Next.js static export) di Firebase Hosting / Cloudflare Pages | Cepat, SEO, murah |
| CI/CD | GitHub Actions: lint, test, build AAB, deploy Functions; Fastlane/Play Console internal track | |

## 3. Alur ekstraksi (sequence)

```mermaid
sequenceDiagram
  participant U as Pengguna
  participant A as App Flutter
  participant S as Storage
  participant F as CF extractTasks
  participant Q as Firestore (quota)
  participant M as Model AI

  U->>A: tempel teks / rekam / foto / share
  opt audio atau foto
    A->>S: upload captures/{uid}/{captureId}.m4a|jpg
  end
  A->>F: extractTasks({captureId, type, text|storagePath, clientNow, timezone})
  F->>Q: transaksi: cek & reservasi kuota
  alt kuota habis
    F-->>A: error QUOTA_EXCEEDED
  else
    F->>M: prompt + skema JSON (+ media)
    M-->>F: JSON {transcript?, ocrText?, tasks[]}
    F->>F: validasi skema, normalisasi tanggal, hitung needsReview
    F->>Q: commit kuota (rollback bila gagal)
    F-->>A: {captureId, sourceText, proposals[]}
  end
  A->>U: layar Tinjau Hasil
  U->>A: edit + Setujui dan jadwalkan
  A->>A: tulis tasks/{taskId} (offline OK) + jadwalkan notifikasi lokal
```

## 4. Strategi notifikasi (komponen paling kritis)

1. **Sumber kebenaran:** dokumen `tasks` di Firestore (field `reminders[]` berisi waktu absolut UTC).
2. **Eksekusi:** notifikasi **lokal** dijadwalkan di perangkat → tetap berbunyi tanpa internet.
3. **Rekonsiliasi** (`ReminderScheduler.reconcile()`) dijalankan saat: aplikasi dibuka, boot (`RECEIVE_BOOT_COMPLETED`), update aplikasi, perubahan zona waktu, dan saat snapshot Firestore berubah (tugas dibuat di perangkat lain). Algoritma: ambil semua tugas aktif → hitung set notifikasi yang seharusnya ada → batalkan yang tak lagi relevan → jadwalkan yang belum ada. ID notifikasi deterministik = hash(`taskId`, `offset`).
4. **Android exact alarm:** pakai `SCHEDULE_EXACT_ALARM`; jika ditolak pengguna/sistem (Android 14+ default ditolak untuk app baru), fallback ke inexact + tampilkan banner minta izin. **Cek kebijakan Google Play** soal `USE_EXACT_ALARM` sebelum dipakai (lihat dok 13, D-05).
5. **FCM** di MVP hanya untuk *silent push* "ada perubahan, rekonsiliasi" antar-perangkat. Push pengingat dari server baru dipakai untuk fitur kelompok (Fase 3).
6. Batas iOS: maksimal 64 notifikasi lokal terjadwal → jadwalkan hanya 60 terdekat; sisanya saat rekonsiliasi berikutnya.

## 5. Struktur repositori (monorepo usulan)

```
nots/
├── app/                      # Flutter
│   ├── lib/
│   │   ├── core/             # theme, router, env, utils (date, tz)
│   │   ├── data/             # repositories, Firestore DTO, functions client
│   │   ├── domain/           # entity Task, Capture, Proposal; use cases
│   │   ├── features/
│   │   │   ├── onboarding/
│   │   │   ├── reminders/    # daftar, detail, cari
│   │   │   ├── capture/      # teks, suara, foto, share
│   │   │   ├── review/       # Tinjau Hasil
│   │   │   ├── settings/
│   │   │   └── notifications/# ReminderScheduler
│   │   └── main.dart
│   └── test/
├── functions/                # Cloud Functions (TypeScript)
│   ├── src/
│   │   ├── extract/          # handler, prompt, schema (zod), date-normalizer
│   │   ├── ai/               # adaptor: geminiProvider, fallbackProvider
│   │   ├── quota/
│   │   ├── account/          # onUserCreate, deleteAccount, exportData
│   │   └── billing/          # (pasca-beta) verifikasi Play
│   └── test/
├── eval/                     # set uji AI (100+ sampel) + runner + laporan
├── web/                      # landing page
├── firestore.rules
├── storage.rules
├── firestore.indexes.json
└── docs/                     # dokumen ini
```

## 6. Lingkungan

| Env | Project Firebase | Kegunaan |
|-----|------------------|----------|
| `dev` | `nots-dev` | Pengembangan + Emulator Suite lokal |
| `staging` | `nots-staging` | Beta tertutup (Play internal/closed testing) |
| `prod` | `nots-prod` | Rilis publik |

Flutter flavors `dev/staging/prod`; Functions dideploy per project via `firebase use`.

## 7. Architecture Decision Records

| ID | Keputusan | Status | Alternatif yang ditolak & alasan |
|----|-----------|--------|----------------------------------|
| ADR-01 | Flutter untuk Android + iOS | Diterima (BP) | Native Kotlin/Swift → 2x kerja; React Native → tim lebih paham Dart *(konfirmasi)* |
| ADR-02 | Firebase serverless | Diterima (BP) | Backend sendiri (Node + Postgres) → ops lebih berat untuk tim 1 orang |
| ADR-03 | Notifikasi lokal sebagai mekanisme utama, bukan push server | Diusulkan | Push FCM terjadwal → gagal saat offline, tergantung Doze; lebih mahal |
| ADR-04 | Satu panggilan model multimodal untuk transkripsi/OCR **+** ekstraksi | Diusulkan | Pipeline terpisah (STT + OCR + LLM) → 3 vendor, latensi & biaya lebih tinggi. Tetap bisa dipecah lewat adaptor bila akurasi kurang |
| ADR-05 | OCR on-device (ML Kit) hanya untuk pratinjau & sorot tanggal; ekstraksi final tetap di server | Diusulkan | OCR server saja → pratinjau lambat; on-device saja → akurasi tulisan tangan kurang |
| ADR-06 | Output AI dipaksa skema JSON + divalidasi server (zod) | Diterima | Parsing teks bebas → rapuh |
| ADR-07 | Normalisasi tanggal relatif dilakukan **model + validasi deterministik** di server (bandingkan dengan `clientNow`) | Diusulkan | Hanya model → rentan salah hari; hanya rule-based → tidak paham konteks |
| ADR-08 | Monorepo | Diusulkan | Multi-repo → overhead untuk tim kecil |
| ADR-09 | Firestore region `asia-southeast2` (Jakarta) | Diusulkan | Region US → latensi + pertimbangan UU PDP. **Catatan:** region tidak bisa diubah setelah dibuat |
