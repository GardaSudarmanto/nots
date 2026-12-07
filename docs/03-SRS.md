# 03 — Kebutuhan Fungsional & Non-Fungsional (SRS)

Setiap kebutuhan diberi ID agar bisa dirujuk di tiket, commit, dan kasus uji. Kata **HARUS** = wajib MVP, **SEBAIKNYA** = diinginkan.

---

## A. Kebutuhan Fungsional (FR)

### Autentikasi
| ID | Kebutuhan |
|----|-----------|
| FR-01 | Sistem HARUS mendukung login Google via Firebase Authentication. |
| FR-02 | Sistem HARUS membuat dokumen `users/{uid}` saat login pertama (via trigger `onUserCreate`) dengan `plan = "free"`. |
| FR-03 | Sistem HARUS menyediakan logout dan hapus akun permanen (lihat FR-40). |

### Tangkap & Ekstraksi
| ID | Kebutuhan |
|----|-----------|
| FR-10 | Aplikasi HARUS menerima input teks 5–5.000 karakter. |
| FR-11 | Aplikasi HARUS merekam audio maks 120 detik (AAC/M4A mono 16 kHz, ±1 MB/menit). |
| FR-12 | Aplikasi HARUS menerima gambar dari kamera/galeri, dikompres ke JPEG/WebP ≤ 1.600 px & ≤ 1 MB. |
| FR-13 | Aplikasi Android HARUS terdaftar sebagai target *share intent* `text/plain` dan `image/*`. |
| FR-14 | Backend HARUS mengekstrak 0..N usulan tugas per input dengan field: `title`, `course`, `dueDate`, `dueTime`, `confidence` per field, `sourceSpan` (lihat dok 06). |
| FR-15 | Backend HARUS menerima `clientNow` (ISO 8601 + offset) dan `timezone` (IANA) untuk menyelesaikan tanggal relatif ("besok", "Jumat depan"). |
| FR-16 | Untuk audio, backend HARUS mengembalikan transkrip; untuk foto, teks hasil OCR — keduanya ditampilkan & dapat diedit pengguna, lalu bisa diekstrak ulang **tanpa memotong kuota kedua kali** dalam 10 menit (`captureId` sama). |
| FR-17 | Usulan dengan `confidence < 0,7` di field tanggal/jam, atau field kosong, HARUS ditandai `needsReview = true`. |
| FR-18 | Jika ada tanggal tanpa jam, sistem HARUS mengisi 23:59 waktu lokal dan menandai `needsReview`. |
| FR-19 | Sistem HARUS menolak ekstraksi bila kuota habis dengan kode `QUOTA_EXCEEDED` dan tetap mengizinkan input manual. |

### Konfirmasi & Pengingat
| ID | Kebutuhan |
|----|-----------|
| FR-20 | Pengingat HANYA boleh dibuat setelah aksi eksplisit pengguna "Setujui dan jadwalkan". |
| FR-21 | Setiap tugas HARUS punya 1..5 offset pengingat; pilihan bawaan 60, 180, 1.440 menit sebelum tenggat. |
| FR-22 | Aplikasi HARUS menjadwalkan notifikasi lokal untuk tiap offset yang masih di masa depan. |
| FR-23 | Aplikasi HARUS menjadwalkan ulang semua notifikasi saat: boot perangkat, update aplikasi, login di perangkat baru, perubahan zona waktu, dan edit tugas. |
| FR-24 | Notifikasi HARUS menyediakan aksi *Snooze* dan *Tandai selesai* yang berjalan tanpa membuka UI. |
| FR-25 | Data tugas HARUS tersinkron ke Firestore dan tersedia offline (persistensi Firestore). |

### Daftar & Pencarian
| ID | Kebutuhan |
|----|-----------|
| FR-30 | Daftar HARUS bisa difilter Hari ini, Besok, 7 hari, Semua, dan Selesai. |
| FR-31 | Pencarian HARUS mencocokkan judul, mata kuliah, dan teks sumber, tidak peka huruf besar/kecil & aksen. |
| FR-32 | Tugas dengan tenggat ≤ 24 jam HARUS diberi penanda "Mendekati tenggat". |

### Privasi, Kuota, Paket
| ID | Kebutuhan |
|----|-----------|
| FR-40 | Hapus akun HARUS menghapus `users/{uid}`, seluruh subkoleksi, file `captures/{uid}/**` di Storage, dan akun Auth. |
| FR-41 | File media sumber (audio/foto) HARUS dihapus otomatis ≤ 30 hari setelah ekstraksi kecuali pengguna memilih menyimpannya *(lihat keputusan D-07)*. |
| FR-42 | Kuota bulanan HARUS dihitung server-side secara atomik (transaksi Firestore). |
| FR-43 | Status paket (`free`/`pro`/`org`) HARUS hanya bisa diubah oleh backend (bukan klien). |
| FR-44 | Ekspor data pribadi (JSON) SEBAIKNYA tersedia dari Pengaturan (hak akses data — UU PDP). |

---

## B. Kebutuhan Non-Fungsional (NFR)

### Performa
| ID | Kebutuhan | Target |
|----|-----------|--------|
| NFR-01 | Latensi ekstraksi teks (p50 / p95) | ≤ 3 dtk / ≤ 6 dtk |
| NFR-02 | Latensi ekstraksi suara 60 dtk & foto (p95) | ≤ 10 dtk |
| NFR-03 | Cold start aplikasi ke Daftar (Android mid-range, mis. RAM 4 GB) | ≤ 2,5 dtk |
| NFR-04 | Waktu total input → terjadwal (pengguna terlatih) | < 30 dtk |
| NFR-05 | Ukuran APK/AAB terunduh | ≤ 30 MB |

### Keandalan
| ID | Kebutuhan | Target |
|----|-----------|--------|
| NFR-10 | Pengingat tampil ≤ 1 menit dari jadwal pada matriks perangkat uji | ≥ 99% |
| NFR-11 | Ekstraksi gagal → retry otomatis 1x, lalu fallback ke penyedia/model cadangan | — |
| NFR-12 | Crash-free users | ≥ 99,5% |
| NFR-13 | Tidak ada kehilangan data tugas yang sudah disetujui (offline-first) | 0 kasus |

### Keamanan & Privasi
| ID | Kebutuhan |
|----|-----------|
| NFR-20 | Semua lalu lintas via HTTPS/TLS 1.2+. Data at-rest terenkripsi (default Google Cloud). |
| NFR-21 | Firestore & Storage Security Rules: pengguna hanya bisa membaca/menulis dokumen miliknya. |
| NFR-22 | Firebase App Check wajib untuk Cloud Functions (mencegah penyalahgunaan kuota AI). |
| NFR-23 | Kunci API penyedia AI HANYA di backend (Secret Manager), tidak pernah di aplikasi. |
| NFR-24 | Log server tidak boleh menyimpan isi teks/transkrip pengguna; hanya metadata (panjang, latensi, token, kode error). |
| NFR-25 | Data pengguna tidak dipakai melatih model pihak ketiga — pilih API/tier yang tidak memakai data untuk training. |
| NFR-26 | Lokasi data: region `asia-southeast2` (Jakarta) untuk Firestore, Storage, Functions. |

### Biaya
| ID | Kebutuhan | Target |
|----|-----------|--------|
| NFR-30 | Biaya AI per ekstraksi teks | ≤ Rp5 |
| NFR-31 | Biaya AI + cloud per MAU | ≤ Rp400/bulan |
| NFR-32 | Alert anggaran GCP di 50%, 80%, 100% dari plafon bulanan | — |
| NFR-33 | *Rate limit* per pengguna: maks 10 ekstraksi/menit, 100/hari (juga untuk Pro) | — |

### Kegunaan & Aksesibilitas
| ID | Kebutuhan |
|----|-----------|
| NFR-40 | Semua teks UI berbahasa Indonesia santai-sopan; tanpa jargon teknis. |
| NFR-41 | Target sentuh ≥ 48 dp; kontras teks ≥ 4,5:1 (WCAG AA). |
| NFR-42 | Mendukung ukuran huruf sistem hingga 130% tanpa teks terpotong. |
| NFR-43 | Label aksesibilitas (TalkBack) pada semua tombol ikon. |
| NFR-44 | Aksi utama di bagian bawah layar (jangkauan ibu jari). |

### Kompatibilitas
| ID | Kebutuhan |
|----|-----------|
| NFR-50 | Android 8.0 (API 26) ke atas; target SDK mengikuti syarat Google Play terbaru. |
| NFR-51 | iOS 15+ (saat rilis iOS). |
| NFR-52 | Landing page: Chrome/Safari/Firefox 2 versi terakhir, mobile-first. |

### Maintainability
| ID | Kebutuhan |
|----|-----------|
| NFR-60 | Cakupan unit test logika domain (parsing tanggal, kuota, penjadwalan) ≥ 80%. |
| NFR-61 | Prompt AI & skema versi-terkontrol di repo; setiap perubahan prompt harus lolos set evaluasi (dok 06). |
| NFR-62 | Konfigurasi yang sering diubah (model AI, kuota, teks banner) lewat Remote Config, bukan rilis ulang. |
