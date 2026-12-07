# 13 — Keputusan Terbuka & Risiko Teknis

Butir di bawah ditemukan saat menerjemahkan business plan ke spesifikasi. **Putuskan sebelum/di Sprint 0**, catat jawabannya di kolom "Keputusan".

## A. Keputusan yang dibutuhkan

| ID | Pertanyaan | Opsi & rekomendasi | Dampak | Keputusan |
|----|-----------|--------------------|--------|-----------|
| D-01 | Kapan "bulan 1" dimulai? | **Rekomendasi: Maret 2027** → rilis publik Agustus 2027 bertepatan dengan penerimaan mahasiswa baru (BP §4.5). Mulai lebih awal = rilis saat libur semester. | Jadwal & kampanye | |
| D-02 | Penyedia AI utama & cadangan | **Rekomendasi:** model kelas Flash/Flash-Lite via Vertex AI (region terdekat, data tidak dipakai training, satu ekosistem dengan Firebase); cadangan: penyedia lain dengan structured output. Putuskan setelah eval di S4 membandingkan ≥ 2 model. | Biaya, akurasi, privasi | |
| D-03 | "Coba Versi Web" di landing page (BP Tabel 34) — ada web app di MVP? | (a) Tidak di MVP, ganti tombol jadi "Gabung daftar tunggu"; (b) Flutter Web build terbatas (tanpa notifikasi andal). **Rekomendasi: (a)** — notifikasi web tidak bisa diandalkan & menambah beban 1 dev. | Scope | |
| D-04 | Login selain Google? | MVP Google saja (BP). Untuk iOS **wajib** tambah Sign in with Apple. Pertimbangkan email/OTP bila banyak mahasiswa tidak mau pakai akun Google pribadi. | Onboarding, iOS review | |
| D-05 | Izin exact alarm Android | `SCHEDULE_EXACT_ALARM` (pengguna harus izinkan di Android 14+) vs `USE_EXACT_ALARM` (otomatis, tapi Google Play membatasi untuk app yang fungsi intinya alarm/kalender). **Rekomendasi:** `SCHEDULE_EXACT_ALARM` + pre-prompt + fallback inexact; **cek kebijakan Play terbaru** apakah aplikasi pengingat memenuhi syarat `USE_EXACT_ALARM`. | Keandalan pengingat | |
| D-06 | Waktu pengingat default | Usulan: 1 hari + 3 jam sebelum. Uji A/B di beta. | Retensi | |
| D-07 | Simpan media asli (foto/suara)? | (a) hapus ≤ 30 hari (privasi, murah) — **rekomendasi**; (b) simpan selamanya agar "pencarian lintas foto/suara" (fitur Pro) bisa menampilkan foto asli. Teks hasil transkrip/OCR tetap disimpan di kedua opsi, jadi pencarian tetap jalan. | Privasi, biaya, fitur Pro | |
| D-08 | Arti "Rabu depan" | Ambigu di bahasa sehari-hari (Rabu terdekat vs Rabu minggu depan). Usulan: tafsir "minggu berikutnya" + **selalu tandai Perlu dicek** bila jaraknya ≤ 7 hari. Validasi dengan survei kecil ke 20 mahasiswa. | Akurasi AI | |
| D-09 | Paket Organisasi: bayar lewat mana? | Bila fitur dipakai di dalam app, Google Play mewajibkan Play Billing untuk barang digital. Opsi: (a) Play Billing (komisi 15%); (b) jual via web/invoice untuk organisasi (B2B) — cek kebijakan. BP mengasumsikan biaya 2% (gateway) → **perlu verifikasi**, bisa mengubah proyeksi. | Keuangan | |
| D-10 | Kuota Gratis 30 ekstraksi/bulan vs asumsi biaya 40 ekstraksi/MAU | Tidak konflik (rata-rata termasuk pengguna Pro), tapi pantau: bila mayoritas pengguna gratis mentok kuota di minggu ujian → turunkan friksi atau beri bonus musim ujian. | Konversi, retensi | |
| D-11 | Akun Play Console: pribadi atau organisasi (CV)? | Organisasi butuh D-U-N-S (bisa beberapa minggu) tapi lebih kredibel & tidak terkena syarat 12 penguji/14 hari. Pribadi lebih cepat. **Rekomendasi:** mulai urus D-U-N-S segera setelah CV berdiri; sementara pakai akun pribadi untuk internal testing. | Jadwal rilis | |
| D-12 | Kepemilikan kode | Kode ditulis sebelum CV berdiri → perlu klausul pengalihan HKI di perjanjian pendiri. | Legal / investor | |
| D-13 | Bahasa pemrograman backend | Usulan TypeScript (ekosistem Firebase paling matang). Alternatif Python bila tim lebih nyaman. | Produktivitas | |
| D-14 | Usia minimum pengguna | 17+ atau 18+ (konsekuensi persetujuan orang tua menurut UU PDP). | Legal | |

## B. Inkonsistensi kecil di business plan (untuk revisi dokumen BP)

| Lokasi | Catatan |
|--------|---------|
| §3.4 vs Tabel 9 | Teks menyebut "enam layar utama", tabel memuat 7 (termasuk Tinjau Hasil). |
| Tabel 2 | Catatan sendiri menyebut selisih total PDDikti — verifikasi sebelum pengajuan dana. |
| Tabel 10 vs §5.1 | BP menyebut "transkripsi suara" & "pengenalan teks" terpisah; spesifikasi ini mengusulkan satu panggilan multimodal (ADR-04) — sesuaikan narasi bila diterima. |
| Tabel 24 | Biaya pembayaran paket Organisasi 2% mengasumsikan gateway non-store (lihat D-09). |

## C. Risiko teknis utama

| Risiko | Kemungkinan | Dampak | Mitigasi | Pemilik |
|--------|-------------|--------|----------|---------|
| Notifikasi dimatikan OS (Xiaomi/Oppo/Vivo) | Tinggi | Tinggi — inti produk | Matriks uji (dok 09 §3), panduan baterai per merek, rekonsiliasi saat app dibuka, banner peringatan | CTO |
| Akurasi tanggal bahasa informal < 90% | Sedang | Tinggi | Set eval sejak S0, parser deterministik, wajib Tinjau Hasil, data koreksi | CTO |
| Share intent berperilaku beda antar versi WhatsApp | Sedang | Sedang | Uji di WA & WA Business; fallback "salin lalu buka NOTS" (deteksi clipboard dengan izin) | CTO |
| Kenaikan tarif API AI (BP: kemungkinan Jan 2027) | Sedang | Sedang | Adaptor multi-model, eval ≥ 2 model, kuota, model via Remote Config | CTO |
| Single developer (bus factor 1) | Tinggi | Tinggi | Dokumentasi ini, kode ber-test, ADR, CI/CD otomatis, akses project dibagi ke CEO | CTO + CEO |
| Penyalahgunaan endpoint AI (biaya bocor) | Rendah | Tinggi | App Check, rate limit, alert anggaran, kill-switch Remote Config | CTO |
| Review Play Store tertunda/ditolak | Sedang | Sedang | Siapkan kebijakan & Data Safety lebih awal, closed testing sejak S8 | CEO |
| Jadwal kuliah tim bentrok (UTS/UAS) | Tinggi | Sedang | Sprint ringan saat minggu ujian, buffer 1 sprint sebelum beta | Semua |
