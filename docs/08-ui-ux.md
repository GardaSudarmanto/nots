# 08 — Spesifikasi UI/UX

Mengacu pada BP Bab 3.4–3.5 (Tabel 8 & 9) dan prototype Figma. Prinsip: **satu tujuan per layar, aksi utama di bawah, teks singkat berbahasa Indonesia.**

## 1. Peta navigasi

```mermaid
flowchart TD
  W[1. Selamat Datang] -->|Lanjutkan dengan Google| L[2. Daftar Pengingat]
  L -->|Pengingat baru| C{Buat / Tangkap}
  C --> T[3. Teks]
  C --> V[4. Suara]
  C --> P[5. Foto]
  C --> M[Buat manual]
  SH[WhatsApp → Bagikan] --> S[6. Dibagikan ke NOTS]
  T -->|Ekstrak dan tinjau| A[AI menganalisis…]
  V -->|Tinjau hasil ekstraksi| A
  P -->|Tinjau hasil| A
  S -->|Lanjut ke konfirmasi| R
  A --> R[7. Tinjau Hasil]
  M --> R
  R -->|Setujui dan jadwalkan| L
  L --> D[Detail tugas]
  L --> ST[Pengaturan]
  N[Notifikasi] -->|tap| D
```

Bilah navigasi bawah: **Pengingat · Buat · Pengaturan**.

## 2. Daftar layar & state

| No | Layar | Elemen utama | State yang wajib didesain |
|----|-------|--------------|---------------------------|
| 1 | Selamat Datang | Slogan, ilustrasi pesan → pengingat, 3 langkah, tombol Google | loading login, gagal login, offline |
| 2 | Daftar Pengingat | Sapaan, cari, filter chip, kartu tugas (judul, matkul, tenggat relatif "Besok 23.59"), chip "Mendekati tenggat", FAB/tombol "Pengingat baru" | kosong, loading skeleton, offline banner, notifikasi mati banner, hasil cari kosong |
| 3 | Tangkap: Teks | Kontrol segmen Teks/Suara/Foto, textarea + tombol tempel, hint WhatsApp, catatan "belum jadi pengingat sebelum dikonfirmasi", sisa kuota, tombol "Ekstrak dan tinjau" | kosong (tombol nonaktif), terlalu panjang, kuota habis |
| 4 | Tangkap: Suara | Tombol rekam besar, gelombang, timer (maks 2:00), transkrip bisa diedit, "Tinjau hasil ekstraksi" | izin ditolak, merekam, memproses, transkrip kosong |
| 5 | Tangkap: Foto | Kamera/galeri, pratinjau dengan sorotan tanggal, teks terpilih bisa diedit, "N tanggal terdeteksi" | izin ditolak, tidak ada teks, memproses |
| 6 | Dibagikan ke NOTS | Bubble pesan yang diteruskan, kartu Usulan Pengingat "Perlu dicek", "NOTS hanya membaca pesan yang kamu bagikan", Lanjut ke konfirmasi / Batalkan impor | belum login, AI gagal |
| — | AI menganalisis | Animasi kilau + teks "Mencari tugas dan tenggat…" (maks ±10 dtk, lalu opsi "Isi manual") | timeout |
| 7 | Tinjau Hasil | Kartu usulan (mint + ikon kilau): judul, matkul, tanggal, jam — editable; chip "Perlu dicek" + alasan; pilihan pengingat 1 jam / 3 jam / 1 hari; teks "AI bisa salah"; "Setujui dan jadwalkan"; "Hasil AI salah?" | 0 usulan ("Tidak ketemu tugas — isi manual?"), banyak usulan (centang), tanggal lewat |
| — | Detail Tugas | Semua field, teks sumber, daftar pengingat, Edit, Tandai selesai, Hapus | |
| — | Pengaturan | Profil, pengingat default, notifikasi & baterai, paket & kuota, privasi (ekspor, hapus akun), bantuan, versi | |
| — | Izin notifikasi (pre-prompt) | Ilustrasi + alasan 1 kalimat + "Izinkan" | |

## 3. Design tokens (dari BP Tabel 8 — nilai hex usulan, finalkan di Figma)

| Token | Nilai usulan | Pemakaian |
|-------|--------------|-----------|
| `color.bg` | `#FBF7F0` (krem) | latar |
| `color.surface` | `#FFFFFF` | kartu |
| `color.primary` | `#0F766E` (teal) | tombol aksi utama, tautan |
| `color.onPrimary` | `#FFFFFF` | |
| `color.ai` | `#DDF5EC` (mint) | area hasil AI |
| `color.textPrimary` | `#1F2A27` | |
| `color.textSecondary` | `#5E6F69` (abu-hijau) | |
| `color.warning` | `#A34A06` (awalnya #B45309, gagal kontras di atas mint) | "Mendekati tenggat", "Perlu dicek" |
| `color.danger` | `#B91C1C` | hapus, terlambat |
| `font.family` | Plus Jakarta Sans *(usulan; sans-serif geometris, gratis, karya lokal)* | |
| `font.size` | display 28 · title 20 · body 16 · body-sm 14 · caption 12 | |
| `radius` | kartu 16 · tombol pil 999 · input 12 | |
| `spacing` | kelipatan 4 (4, 8, 12, 16, 24, 32) | |
| Komponen | tombol pil penuh, segmented control, kartu bulat, bottom nav, chip filter | |

Cek kontras teal `#0F766E` di atas krem/putih ≥ 4,5:1 (NFR-41).

## 4. Microcopy kunci

| Konteks | Teks |
|---------|------|
| Slogan | Kuliah jalan. Tenggat aman. |
| 3 langkah | Tangkap · Konfirmasi · Diingatkan |
| Hint tangkap teks | Tempel pesan dari grup WhatsApp, pengumuman LMS, atau ketik sendiri. |
| Catatan konfirmasi | Belum jadi pengingat sebelum kamu cek dan setujui. |
| Loading AI | Mencari tugas dan tenggat… |
| Disclaimer AI | AI bisa salah. Cek dulu sebelum dijadwalkan. |
| Perlu dicek – jam | Jam nggak disebut, kami pasang 23.59. Ubah kalau perlu. |
| Perlu dicek – tanggal | Tanggalnya kurang jelas. Pastikan lagi, ya. |
| Toast sukses | Pengingat dijadwalkan 🎉 |
| Kuota habis | Kuota AI bulan ini sudah habis. Kamu tetap bisa bikin pengingat manual. |
| Share privasi | NOTS hanya membaca pesan yang kamu bagikan. |
| Notifikasi | ⏰ {judul} · tenggat {Jumat, 11 Des 23.59} |
| Kosong | Belum ada tugas. Tempel pesan dari grup untuk mulai. |

## 5. Aturan format waktu

- Relatif bila ≤ 7 hari: "Hari ini 23.59", "Besok 07.00", "Jumat 23.59".
- Absolut bila > 7 hari: "Sen, 21 Des 10.00".
- Pemisah jam memakai titik (format Indonesia): `23.59`.
- Lewat tenggat: "Terlambat 2 jam" (merah).

## 6. Aksesibilitas
Target sentuh ≥ 48 dp, label TalkBack untuk ikon, dukung font 130%, jangan mengandalkan warna saja (chip juga berikon/berteks).

## 7. Deliverable desain sebelum sprint 2
- [ ] Figma: 7 layar utama + state di tabel §2
- [ ] Komponen library dengan token §3
- [ ] Prototype klik alur happy path (sudah ada — perbarui dengan state error)
- [ ] Aset Play Store: ikon, feature graphic, 5 tangkapan layar berketerangan bahasa Indonesia
