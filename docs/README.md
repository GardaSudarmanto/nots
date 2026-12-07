# NOTS — Dokumen Perencanaan Pra-Development

> **Kuliah jalan. Tenggat aman.**
> Aplikasi catatan & pengingat pintar berbasis AI untuk mahasiswa Indonesia.
> Sumber utama: *Business Plan NOTS — Kelompok 1 (ITS, 2026)*.

Folder ini berisi semua dokumen yang perlu disepakati **sebelum menulis kode**. Business plan menjawab *kenapa* dan *untuk siapa*; dokumen di sini menjawab *apa persisnya yang dibangun, bagaimana, dan kapan*.

## Urutan baca

| # | Dokumen | Isi | Pemilik |
|---|---------|-----|---------|
| 01 | [PRD — Product Requirements](01-PRD.md) | Masalah, tujuan, scope MVP, non-goal, metrik sukses | CEO + CTO |
| 02 | [User Stories & Acceptance Criteria](02-user-stories.md) | Epik, cerita pengguna, kriteria terima (Given/When/Then), prioritas | CTO |
| 03 | [Kebutuhan Fungsional & Non-Fungsional (SRS)](03-SRS.md) | FR-xx dan NFR-xx yang bisa diuji | CTO |
| 04 | [Arsitektur Teknis & ADR](04-arsitektur.md) | Diagram sistem, pilihan teknologi, struktur proyek, notifikasi | CTO |
| 05 | [Model Data & Security Rules](05-model-data.md) | Koleksi Firestore, field, indeks, aturan akses | CTO |
| 06 | [Spesifikasi AI Ekstraksi](06-spesifikasi-ai.md) | Pipeline, prompt, skema JSON, aturan tanggal, evaluasi, biaya | CTO |
| 07 | [Kontrak API (Cloud Functions)](07-api.md) | Endpoint, request/response, error, kuota | CTO |
| 08 | [Spesifikasi UI/UX](08-ui-ux.md) | Daftar layar, state, navigasi, design token, microcopy | Javed + CTO |
| 09 | [Rencana Pengujian](09-rencana-pengujian.md) | Unit/integrasi/E2E, uji AI, uji kebergunaan, uji notifikasi | CTO + Javed |
| 10 | [Keamanan, Privasi & Kepatuhan](10-privasi-keamanan.md) | UU PDP, PSE, kebijakan toko aplikasi, retensi data | CEO + CTO |
| 11 | [Analitik & KPI](11-analitik.md) | Taksonomi event, funnel AARRR, dashboard | Javed |
| 12 | [Roadmap & Sprint Plan](12-roadmap-sprint.md) | Bulan 1–6 per sprint, milestone, Definition of Done | Semua |
| 13 | [Keputusan Terbuka & Risiko Teknis](13-keputusan-terbuka.md) | Hal yang **harus diputuskan** sebelum/selama sprint 1 | Semua |

## Prinsip yang mengikat semua dokumen

1. **Tangkap → Konfirmasi → Diingatkan.** AI hanya *mengusulkan*; pengingat **tidak pernah** dibuat tanpa tombol *Setujui*.
2. **Pengingat inti selalu gratis.** Yang dibatasi hanya kuota ekstraksi AI (30/bulan di paket Gratis), bukan jumlah pengingat.
3. **Input < 30 detik.** Dari pesan WhatsApp sampai pengingat terjadwal.
4. **Privasi by default.** NOTS hanya membaca apa yang dibagikan pengguna; data bisa dihapus kapan saja.
5. **AI bisa diganti.** Penyedia model dibungkus satu lapisan adaptor agar bisa berganti tanpa rilis ulang aplikasi.
6. **Biaya mengikuti pendapatan.** Rekrutmen & kenaikan anggaran hanya setelah pemicu pendapatan tercapai (BP Bab VI.7).

## Status

| Dokumen | Status |
|---------|--------|
| Semua | **Draft v0.1** — perlu review tim, terutama [13-keputusan-terbuka.md](13-keputusan-terbuka.md) |
| [dev/setup.md](dev/setup.md) | Panduan setup pengembangan & checklist konsol Sprint 0 |
