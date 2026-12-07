# 02 — User Stories & Acceptance Criteria

Prioritas memakai **MoSCoW** (M = Must, S = Should, C = Could, W = Won't untuk MVP). Estimasi dalam *story point* (SP, skala Fibonacci) — kasar, untuk perencanaan sprint di [12-roadmap-sprint.md](12-roadmap-sprint.md).

---

## Epik E1 — Onboarding & Akun

### US-1.1 Masuk dengan Google · **M** · 3 SP
*Sebagai mahasiswa, saya ingin masuk dengan akun Google agar tidak perlu membuat kata sandi baru.*
- **Given** layar Selamat Datang, **when** saya menekan "Lanjutkan dengan Google" dan memilih akun, **then** saya masuk ke Daftar Pengingat dan profil saya dibuat di backend.
- **Given** saya menutup dialog Google, **then** saya tetap di Selamat Datang tanpa pesan error yang menakutkan.
- **Given** saya sudah pernah masuk, **when** membuka aplikasi lagi, **then** langsung ke Daftar Pengingat (sesi tersimpan).

### US-1.2 Izin notifikasi yang dijelaskan · **M** · 2 SP
*Sebagai pengguna baru, saya ingin tahu kenapa NOTS butuh izin notifikasi sebelum diminta.*
- **Given** pertama kali menyetujui pengingat, **then** muncul layar penjelasan singkat → baru dialog izin sistem (Android 13+ `POST_NOTIFICATIONS`).
- **Given** izin ditolak, **then** Daftar Pengingat menampilkan banner "Notifikasi mati — pengingat tidak akan muncul" + tombol ke pengaturan.

### US-1.3 Panduan optimasi baterai · **S** · 3 SP
*Sebagai pengguna Xiaomi/Oppo/Vivo/Samsung, saya ingin panduan agar pengingat tidak dimatikan sistem.*
- **Given** merek perangkat dikenal agresif mematikan aplikasi, **then** Pengaturan menampilkan langkah spesifik merek + tombol membuka pengaturan baterai.

### US-1.4 Hapus akun & semua data · **M** · 3 SP
- **Given** saya di Pengaturan → Hapus akun, **when** saya konfirmasi dua kali, **then** semua dokumen Firestore, file Storage, dan akun Auth saya terhapus ≤ 30 hari (target: segera), dan pengingat lokal dibatalkan.

---

## Epik E2 — Tangkap (Capture)

### US-2.1 Tangkap teks · **M** · 3 SP
*Sebagai Naya, saya ingin menempel teks pengumuman lalu NOTS mencari tugasnya.*
- **Given** tab Teks, **when** saya menempel teks ≥ 5 karakter dan menekan "Ekstrak dan tinjau", **then** muncul indikator "AI menganalisis…" lalu layar Tinjau Hasil.
- Teks > 5.000 karakter ditolak dengan pesan "Terlalu panjang, potong bagian yang berisi tugas saja".
- Tombol nonaktif bila kolom kosong.

### US-2.2 Tangkap suara · **M** · 5 SP
- **Given** tab Suara, **when** saya menekan rekam, **then** gelombang suara tampil dan durasi berjalan; maksimal 2 menit.
- **When** berhenti, **then** transkrip tampil dan **bisa diedit** sebelum "Tinjau hasil ekstraksi".
- Izin mikrofon ditolak → pesan + tautan pengaturan; tab Teks tetap bisa dipakai.

### US-2.3 Tangkap foto · **M** · 5 SP
- **Given** tab Foto, **when** saya memotret/memilih dari galeri, **then** pratinjau foto tampil dengan **teks terdeteksi yang bisa diedit** dan penanda "N tanggal terdeteksi".
- Foto dikompres ≤ 1.600 px sisi terpanjang sebelum diunggah.
- Tidak ada teks terdeteksi → "Tidak ada teks yang terbaca. Coba foto lebih dekat atau ketik manual."

### US-2.4 Bagikan ke NOTS dari WhatsApp · **M** · 5 SP
*Sebagai Naya, saya ingin meneruskan pesan grup ke NOTS tanpa menyalin-tempel.*
- **Given** saya memilih pesan di WhatsApp → Bagikan → NOTS, **then** NOTS terbuka di layar "Dibagikan ke NOTS" berisi pesan tersebut dan kartu Usulan Pengingat berstatus "Perlu dicek".
- Teks penegasan tampil: "NOTS hanya membaca pesan yang kamu bagikan."
- Tombol "Lanjut ke konfirmasi" → Tinjau Hasil; "Batalkan impor" → kembali tanpa menyimpan apa pun.
- Gambar yang dibagikan diperlakukan seperti US-2.3.
- Belum masuk → minta login dulu, lalu **lanjutkan** impor (konten dibagikan tidak hilang).

### US-2.5 Buat pengingat manual · **M** · 2 SP
- Selalu tersedia dari layar Buat dan saat AI gagal / kuota habis. Tidak memotong kuota.

---

## Epik E3 — Konfirmasi (Tinjau Hasil)

### US-3.1 Tinjau & ubah usulan AI · **M** · 5 SP
- **Given** AI mengembalikan ≥ 1 usulan, **then** tiap usulan tampil sebagai kartu (area mint + ikon kilau) berisi judul, mata kuliah, tanggal, jam — semuanya bisa diedit.
- Field dengan keyakinan rendah atau kosong ditandai **"Perlu dicek"** dan tombol Setujui baru aktif setelah tanggal terisi.
- Banyak usulan → bisa centang/uncentang per kartu.
- Teks: "AI bisa salah. Cek dulu sebelum dijadwalkan."

### US-3.2 Pilih waktu pengingat · **M** · 2 SP
- Pilihan: **1 jam / 3 jam / 1 hari sebelum** (bisa pilih lebih dari satu) + "Kustom" (**S**).
- Default: 1 hari **dan** 3 jam sebelum *(usulan; uji saat beta)*.
- Waktu pengingat yang sudah lewat tidak bisa dipilih (dinonaktifkan, dengan alasan).

### US-3.3 Setujui dan jadwalkan · **M** · 3 SP
- **When** saya menekan "Setujui dan jadwalkan", **then** tugas tersimpan, notifikasi lokal terjadwal, kembali ke Daftar dengan tugas baru di atas + toast "Pengingat dijadwalkan".
- Offline saat menyetujui → tersimpan lokal, tersinkron saat online; notifikasi tetap terjadwal.

### US-3.4 Tenggat tanpa jam · **M** · 1 SP
- **Given** AI menemukan tanggal tapi tidak ada jam, **then** jam diisi default **23.59** dan ditandai "Perlu dicek".

---

## Epik E4 — Daftar Pengingat

### US-4.1 Lihat daftar & filter · **M** · 3 SP
- Sapaan ("Pagi, Naya"), kolom cari, filter **Hari ini / Besok / 7 hari / Semua**.
- Urut berdasarkan tenggat terdekat. Tenggat ≤ 24 jam diberi chip **"Mendekati tenggat"**; lewat tenggat → "Terlambat".
- State kosong: ilustrasi + "Belum ada tugas. Tempel pesan dari grup untuk mulai."

### US-4.2 Cari · **M** · 2 SP
- Cari di judul, mata kuliah, dan teks sumber (klien-side untuk MVP).

### US-4.3 Detail, edit, hapus, tandai selesai · **M** · 3 SP
- Edit tugas → pengingat lokal dijadwal ulang. Hapus → dibatalkan. Selesai → pindah ke bagian "Selesai" dan pengingat tersisa dibatalkan.

---

## Epik E5 — Notifikasi

### US-5.1 Pengingat tepat waktu · **M** · 5 SP
- Notifikasi muncul ≤ 1 menit dari jadwal, termasuk saat offline, setelah restart ponsel, dan setelah aplikasi di-*force close* (kecuali sistem memblokir — lihat US-1.3).
- Isi: "⏰ [Judul] — tenggat [Hari, tgl jam]" + nama matkul.

### US-5.2 Aksi dari notifikasi · **M** · 3 SP
- **Snooze** (default 1 jam; **S**: pilihan 15 mnt/1 jam/3 jam) dan **Tandai selesai** tanpa membuka aplikasi; status tersinkron ke server saat ada koneksi.

---

## Epik E6 — Kuota & Paket

### US-6.1 Kuota ekstraksi gratis · **M** · 3 SP
- Setiap ekstraksi AI yang **berhasil** memotong 1 kuota (gagal/timeout tidak). Reset tiap tanggal 1 pukul 00.00 WIB.
- Sisa kuota terlihat di layar Buat ("Sisa 12 dari 30 bulan ini").
- Kuota habis → AI dinonaktifkan dengan pesan ramah + jalur manual + (setelah Pro aktif) tawaran Pro.

### US-6.2 Langganan Pro · **S (pasca-beta)** · 8 SP
- Beli via Google Play Billing (bulanan Rp24.900 / tahunan Rp199.000); status diverifikasi server; kuota menjadi "wajar tanpa batas" (*fair use*, lihat dok 06).

---

## Epik E7 — Umpan balik & riset

### US-7.1 Laporkan hasil AI salah · **S** · 2 SP
- Di Tinjau Hasil: tombol kecil "Hasil AI salah?" → simpan pasangan (input, output AI, hasil koreksi pengguna) **hanya jika pengguna menyetujui** untuk perbaikan model.

### US-7.2 Survei dalam aplikasi · **S** · 2 SP
- Setelah 14 hari aktif & ≥ 5 pengingat: 1 pertanyaan skala + opsional komentar. Maks 1x per 30 hari.

---

## Epik W — Situs web

### US-W.1 Landing page · **M** · 5 SP
- Konten mengikuti BP Tabel 34 (Hero, Masalah, Cara kerja, Fitur, Harga, FAQ, CTA).
- LCP ≤ 2,5 dtk di 4G, schema `SoftwareApplication` + `FAQPage`, GA4 event `click_download`, `click_try_web`, `view_pricing`.

### US-W.2 Kebijakan Privasi & Syarat · **M** · 2 SP
- Wajib online **sebelum** beta tertutup (diperlukan Play Console).

---

## Ringkasan backlog MVP

| Epik | Must SP | Should SP |
|------|---------|-----------|
| E1 Onboarding & Akun | 8 | 3 |
| E2 Tangkap | 20 | – |
| E3 Konfirmasi | 11 | – |
| E4 Daftar | 8 | – |
| E5 Notifikasi | 8 | – |
| E6 Kuota & Paket | 3 | 8 |
| E7 Umpan balik | – | 4 |
| W Situs | 7 | – |
| **Total** | **≈ 65** | **≈ 15** |

Plus fondasi teknis (setup proyek, CI, backend, pipeline AI, set uji) ≈ 30 SP → lihat dok 12.
