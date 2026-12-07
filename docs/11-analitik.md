# 11 — Analitik & KPI

Alat: **Firebase Analytics (GA4)** di aplikasi, GA4 + Search Console di situs, Crashlytics, dan metrik backend (Cloud Logging → BigQuery export bila perlu).
Prinsip: **tidak mengirim isi teks/judul tugas** ke analitik — hanya metadata.

## 1. Taksonomi event aplikasi

| Event | Parameter | Tahap AARRR |
|-------|-----------|-------------|
| `sign_up` | `method=google` | Akuisisi |
| `login` | `method` | — |
| `notif_permission_result` | `granted: bool` | Aktivasi |
| `capture_started` | `type` (text/voice/photo/manual), `origin` (in_app/share) | Aktivasi |
| `extraction_completed` | `type`, `n_proposals`, `n_needs_review`, `latency_ms`, `model` | Aktivasi |
| `extraction_failed` | `type`, `reason` | — |
| `review_field_edited` | `field` (title/course/date/time) | Kualitas AI |
| `reminder_scheduled` | `source`, `ai_assisted`, `n_offsets`, `seconds_since_capture_start` | **Aktivasi** (event kunci) |
| `first_reminder_scheduled` | — | **Aktivasi** |
| `reminder_fired` *(lokal, dicatat saat app dibuka)* | `delay_s` | Retensi |
| `notif_action` | `action` (open/snooze/done) | Retensi |
| `task_completed` | `before_due: bool` | Retensi / nilai sosial |
| `quota_exhausted` | `plan` | Pendapatan |
| `paywall_viewed` / `purchase` | `plan`, `period` | Pendapatan |
| `share_app` / `referral_redeemed` | `channel` | Rujukan |
| `survey_answered` | `score` | CSV |
| `ai_feedback_sent` | `type` | Kualitas AI |

User properties: `plan`, `university` (opsional), `device_brand`, `notif_enabled`.

## 2. Dashboard KPI

| KPI | Definisi | Target | Sumber BP |
|-----|----------|--------|-----------|
| Pengguna terdaftar | kumulatif `sign_up` | 1.500 (bln 6), 10.000 (bln 12) | Tabel 18 |
| MAU | pengguna aktif 28/30 hari | 40% terdaftar | Tabel 18 |
| **Aktivasi** | % pengguna baru dengan `first_reminder_scheduled` di hari 0 | ≥ 60% | usulan |
| Waktu ke pengingat | median `seconds_since_capture_start` | < 30 dtk | Tabel 11 |
| Retensi D1 / D7 / D30 | kohort | 40% / 25% / 15–25% | usulan |
| **Tingkat edit tanggal/jam** | `review_field_edited(date|time)` ÷ usulan | ≤ 15% | proxy akurasi AI |
| % share dari WhatsApp | `capture_started(origin=share)` ÷ total | pantau (pembeda utama) | |
| Konversi ke Pro | pelanggan Pro ÷ MAU | 2% (thn 1) | Tabel 24 |
| Biaya AI+cloud / MAU | billing GCP ÷ MAU | ≤ Rp400 | Tabel 24 |
| Crash-free users | Crashlytics | ≥ 99,5% | NFR-12 |
| "Lebih jarang melewatkan tenggat" | % jawaban positif survei | ≥ 75% | Tabel 32 (CSV) |

## 3. Situs web (BP Tabel 36)

| Indikator | Bulan 6 | Bulan 12 |
|-----------|---------|----------|
| Sesi pencarian organik / bulan | 1.000 | 3.000 |
| Klik unduh ÷ sesi | 6% | 8% |
| Kata kunci di 10 besar | 1 | 3 |
| Backlink berkualitas | 10 | 30 |
| LCP | ≤ 2,5 dtk | ≤ 2,5 dtk |

Event situs: `click_download`, `click_try_web`, `view_pricing`, `faq_open`.

## 4. Atribusi kanal
- UTM di semua tautan konten TikTok/IG/duta kampus → Play Store `referrer`.
- Kode duta kampus (mis. `ITS-NAYA`) di layar onboarding opsional → `user_property: ambassador_code`.
