# 01 — Product Requirements Document (PRD)

**Produk:** NOTS · **Versi dokumen:** 0.1 · **Rilis yang dibahas:** MVP (Fase 1) — beta bulan 5, rilis publik Android bulan 6

---

## 1. Masalah

Mahasiswa menerima info tugas dari banyak arah (grup WhatsApp, LMS, foto papan tulis/pengumuman, ucapan dosen) dan jarang langsung mengubahnya jadi pengingat. Akibatnya tenggat terlewat — bukan karena malas, tapi karena **membuat pengingat itu repot**.

Bukti dari BP:
- 70% dari 229 mahasiswa BK berada di kategori prokrastinasi tinggi; manajemen waktu kontributor terbesar (Muyana, 2018).
- 78% mahasiswa pengguna aplikasi reminder merasa terbantu (Alfian dkk., 2025) → kebutuhan pengingat **ada**, hambatannya di **input**.
- Review mining 52 ulasan kompetitor: Notion (notifikasi senyap), Todoist (pengingat dikunci premium), Google Keep (tidak ada penjadwalan otomatis).

## 2. Solusi singkat

Pengguna **menangkap** info (ketik/tempel, rekam suara, foto, atau *Share* dari WhatsApp) → AI **mengusulkan** tugas + mata kuliah + tanggal + jam tenggat → pengguna **memeriksa & menyetujui** → NOTS **mengingatkan** tepat waktu.

## 3. Pengguna sasaran

| Persona | Deskripsi | Kebutuhan utama |
|---------|-----------|-----------------|
| **Naya** (utama) | Mahasiswi S1 semester 5, aktif organisasi, info tugas dari grup praktikum, sering mengandalkan ingatan | Meneruskan pesan grup → pengingat dalam < 30 detik |
| Mahasiswa sibuk umum | S1 usia 18–24, banyak kanal info | Satu daftar "hari ini" yang bisa dipercaya |
| Pengurus himpunan (Fase 2–3) | Mengelola tugas bersama | Daftar tugas & pengingat kelompok |

Fokus awal geografis: **Surabaya** (akses riset pengguna mudah).

## 4. Tujuan & metrik sukses MVP

| Tujuan | Metrik | Target (sumber BP) |
|--------|--------|--------------------|
| Input cepat | Median waktu dari mulai tangkap → pengingat terjadwal | **< 30 detik** |
| AI akurat | Akurasi tanggal **dan** jam pada set uji 100 sampel | **≥ 90%** |
| Mudah dipakai | Skor SUS (8–10 mahasiswa ITS) | **≥ 68**; keberhasilan tugas ≥ 85% |
| Aktivasi | % pengguna baru yang menjadwalkan ≥ 1 pengingat di sesi pertama | ≥ 60% *(usulan, belum ada di BP)* |
| Retensi | Retensi D30 | ≥ 25% *(usulan)* |
| Pertumbuhan | Pengguna terdaftar | 300 (beta, bln 5) → 1.500 (bln 6) → 10.000 (bln 12) |
| Keandalan pengingat | % pengingat yang tampil ≤ 1 menit dari jadwal (perangkat uji) | ≥ 99% *(usulan)* |
| Biaya | Biaya AI + cloud per MAU | ≤ Rp400/bulan |

## 5. Scope

### 5.1 Masuk MVP (Fase 1)

| ID | Fitur | Catatan |
|----|-------|---------|
| F1 | Masuk dengan akun Google | iOS nanti perlu *Sign in with Apple* juga (lihat dok 13) |
| F2 | Tangkap **Teks** (ketik/tempel) | |
| F3 | Tangkap **Suara** (rekam → transkrip bisa diedit) | |
| F4 | Tangkap **Foto** (kamera/galeri → teks terdeteksi, tanggal disorot) | |
| F5 | **Bagikan ke NOTS** dari WhatsApp/app lain (share intent teks & gambar) | Android dulu |
| F6 | Ekstraksi AI: judul, mata kuliah, tanggal, jam, tingkat keyakinan | Bisa >1 tugas per input |
| F7 | Layar **Tinjau Hasil**: edit, pilih waktu pengingat (1 jam / 3 jam / 1 hari sebelum), *Setujui dan jadwalkan* | Label "Perlu dicek" bila keyakinan rendah |
| F8 | **Buat manual** tanpa AI | Jalur cadangan bila AI gagal / kuota habis |
| F9 | Daftar Pengingat: filter Hari ini / Besok / 7 hari / Semua, penanda "Mendekati tenggat" | |
| F10 | Pencarian tugas & mata kuliah | |
| F11 | Notifikasi lokal + aksi **Snooze** & **Tandai selesai** dari notifikasi | |
| F12 | Kuota 30 ekstraksi AI/bulan (Gratis) + indikator sisa kuota | |
| F13 | Pengaturan: profil, izin notifikasi, panduan optimasi baterai, **hapus akun & data**, kebijakan privasi | Wajib untuk kepatuhan |
| F14 | Survei singkat dalam aplikasi ("Lebih jarang melewatkan tenggat?") | Untuk indikator CSV |
| W1 | Situs landing (Beranda, Kebijakan Privasi, Syarat) | Halaman lain menyusul |

### 5.2 Tidak masuk MVP (sengaja)

- Paket **Pro berbayar** & billing → disiapkan arsitekturnya (field `plan`), aktif setelah beta (lihat dok 12).
- Sinkronisasi kalender, rekomendasi waktu adaptif, widget, ringkasan catatan → **Fase 2**.
- Tugas bersama / paket Organisasi / laporan mingguan → **Fase 2–3**.
- Aplikasi iOS → bulan 7–12.
- Versi web app (tombol "Coba Versi Web" di landing) → **perlu keputusan** (dok 13).
- Integrasi langsung LMS / membaca seluruh chat WhatsApp → **tidak akan pernah** membaca chat yang tidak dibagikan.

## 6. Alur utama (happy path)

```
WhatsApp grup → tekan lama pesan → Share → NOTS
  → layar "Dibagikan ke NOTS" (pratinjau pesan + kartu Usulan Pengingat)
  → "Lanjut ke konfirmasi" → Tinjau Hasil (cek judul/matkul/tanggal/jam, pilih 1 jam/3 jam/1 hari)
  → "Setujui dan jadwalkan" → Daftar Pengingat (tugas baru di atas + toast "Pengingat dijadwalkan")
  → [waktu tiba] notifikasi → Snooze / Tandai selesai
```

## 7. Asumsi

- Mayoritas info tugas berbahasa Indonesia informal, sering campur singkatan ("dl", "tgl", "jam 12 mlm", "kumpul di classroom").
- Zona waktu mengikuti perangkat (WIB/WITA/WIT), default WIB.
- Pengguna punya koneksi internet saat menangkap; pengingat yang sudah dijadwalkan **tetap berbunyi offline**.

## 8. Dependensi & batasan

- Biaya AI dijaga lewat model kelas ringan & kuota (BP: ±Rp2 per ekstraksi teks).
- Tim dev = 1 CTO (Garda) sampai bulan 25 → scope MVP harus muat ±8 sprint (dok 12).
- Dana awal Rp150 juta; anggaran perangkat lunak/infra tahun 1 kecil → pilih layanan *serverless/pay-per-use*.

## 9. Pertanyaan terbuka

Lihat [13-keputusan-terbuka.md](13-keputusan-terbuka.md).
