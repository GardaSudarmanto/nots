# 09 — Rencana Pengujian

## 1. Piramida pengujian

| Level | Alat | Cakupan | Kapan jalan |
|-------|------|---------|-------------|
| Unit (Dart) | `flutter_test`, `mocktail` | format waktu, `ReminderScheduler.reconcile`, filter daftar, pencarian, mapping DTO | setiap PR |
| Unit (TS) | `vitest` | normalisasi tanggal, validasi skema, kuota, error mapping | setiap PR |
| Rules | Firebase Emulator + `@firebase/rules-unit-testing` | semua aturan di dok 05 (positif & negatif) | setiap PR |
| Integrasi backend | Emulator Suite + model AI di-*mock* | `extractTasks` end-to-end, kuota atomik, idempotensi `captureId`, deleteAccount | setiap PR |
| Widget/golden | `flutter_test` golden | 7 layar utama + state penting | setiap PR |
| E2E | `patrol` (bisa interaksi notifikasi & dialog izin) | happy path: login → share → tinjau → jadwal → notifikasi → selesai | nightly + sebelum rilis |
| **Evaluasi AI** | `eval/` runner (dok 06) | akurasi tanggal+jam, recall, presisi, kalibrasi | setiap perubahan prompt/model + mingguan |
| **Notifikasi perangkat nyata** | matriks manual (§3) | ketepatan waktu & ketahanan | tiap rilis beta/prod |
| Kebergunaan | uji moderasi (§4) | SUS, keberhasilan tugas, waktu | bulan 5 (beta) |

Target cakupan: ≥ 80% untuk logika domain (NFR-60).

## 2. Kasus uji kritis (wajib lulus sebelum rilis)

| ID | Skenario | Ekspektasi |
|----|----------|------------|
| TC-01 | Share teks WA berisi 1 tugas → setujui | pengingat terjadwal, < 30 dtk |
| TC-02 | Share teks tanpa tugas | "Tidak ketemu tugas — isi manual?" |
| TC-03 | Kuota ke-31 di paket Gratis | `QUOTA_EXCEEDED`, jalur manual tetap jalan |
| TC-04 | Dua panggilan paralel saat sisa kuota 1 | hanya satu yang lolos (atomik) |
| TC-05 | Setujui saat mode pesawat | tersimpan, notifikasi tetap berbunyi, sinkron saat online |
| TC-06 | Restart ponsel setelah menjadwalkan | notifikasi tetap muncul |
| TC-07 | Ganti zona waktu WIB → WITA | tampilan & jadwal menyesuaikan tenggat absolut |
| TC-08 | Snooze dari notifikasi (app tertutup) | muncul lagi 1 jam kemudian; status tersinkron |
| TC-09 | Tandai selesai dari notifikasi | sisa pengingat tugas itu dibatalkan |
| TC-10 | Edit tenggat | pengingat lama batal, baru terjadwal |
| TC-11 | Login di perangkat kedua | tugas tersinkron & pengingat terjadwal di perangkat kedua |
| TC-12 | Hapus akun | data Firestore & Storage hilang, login ulang = akun baru |
| TC-13 | Pengguna A mencoba baca tugas pengguna B (rules) | ditolak |
| TC-14 | Panggil `extractTasks` tanpa App Check | ditolak |
| TC-15 | Tanggal "jam 12 malam" | 23:59 di tanggal yang sama |
| TC-16 | Input 5.001 karakter | `TEXT_TOO_LONG` |
| TC-17 | Izin notifikasi ditolak | banner peringatan di Daftar |
| TC-18 | Tenggat hasil AI di masa lalu | "Perlu dicek", pengingat yang lewat dinonaktifkan |

## 3. Matriks perangkat notifikasi

Minimal (pinjam/beli 2 ponsel uji sesuai anggaran BP Rp5 juta + perangkat tim):

| Merek / OS | Alasan | Uji |
|------------|--------|-----|
| Xiaomi / Redmi (HyperOS/MIUI) | pangsa besar di mahasiswa, agresif mematikan app | TC-05, 06, 08 + app di-swipe dari recent |
| Oppo / Realme (ColorOS) | sama | sama |
| Samsung (One UI) | "sleeping apps" | sama |
| Vivo (Funtouch/OriginOS) | sama | sama |
| Pixel / Android stock 14+ | referensi exact alarm | sama |
| iPhone (iOS 15+) | saat rilis iOS | batas 64 notifikasi |

Metode: jadwalkan 20 pengingat acak dalam 24 jam, catat selisih waktu tampil. Lulus bila ≥ 99% tampil ≤ 1 menit (NFR-10). Hasil dipakai untuk menulis panduan baterai per merek (US-1.3).

## 4. Protokol uji kebergunaan (beta, bulan 5)

- **Peserta:** 8–10 mahasiswa ITS, campuran jurusan & merek ponsel, belum pernah lihat NOTS.
- **Durasi:** 30 menit per sesi, moderasi tatap muka atau Zoom + rekaman layar (dengan izin).
- **5 tugas inti:**
  1. Masuk dan izinkan notifikasi.
  2. Teruskan pesan WA berisi tugas ke NOTS dan jadwalkan pengingat 1 hari sebelumnya.
  3. Foto pengumuman (disediakan) dan simpan tugasnya.
  4. Rekam suara "kuis kalkulus kamis jam 9 pagi" dan jadwalkan.
  5. Temukan tugas Basis Data lalu tandai selesai.
- **Ukuran:** keberhasilan tugas (≥ 85%), waktu tugas 2 (< 30 dtk), jumlah salah klik, **SUS ≥ 68**, wawancara singkat tentang rasa percaya pada langkah konfirmasi.
- **Output:** laporan temuan berprioritas → backlog sprint 9–10.

## 5. Beta tertutup (bulan 5)

- ±300 pengguna via Google Play **closed testing**; rekrut lewat himpunan & duta kampus.
- Kanal umpan balik: tombol "Hasil AI salah?", form di Pengaturan, grup WA/Discord beta.
- Kriteria keluar beta → rilis publik:
  - Crash-free ≥ 99,5%
  - Akurasi tanggal+jam ≥ 90% (set evaluasi) dan tingkat edit tanggal oleh pengguna ≤ 15%
  - Tidak ada bug P0/P1 terbuka
  - NFR-10 lulus di matriks perangkat
  - Kebijakan privasi & formulir Data Safety Play Console selesai
