# 06 — Spesifikasi AI Ekstraksi

Komponen inti NOTS: mengubah teks/suara/foto berbahasa Indonesia (sering informal) menjadi usulan tugas terstruktur.

## 1. Kontrak keluaran (skema JSON)

Model dipaksa mengeluarkan JSON sesuai skema (structured output / response schema). Server memvalidasi ulang dengan **zod**.

```json
{
  "transcript": "string | null",       // hanya untuk input suara
  "ocrText": "string | null",          // hanya untuk input foto
  "tasks": [
    {
      "title": "Laporan praktikum Modul 3",
      "course": "Basis Data",           // null bila tidak disebut
      "dueDate": "2026-12-11",          // YYYY-MM-DD, null bila tidak ada
      "dueTime": "23:59",               // HH:mm 24 jam, null bila tidak ada
      "dateExpression": "Jumat depan jam 12 malam", // frasa asli yang dipakai
      "confidence": { "title": 0.95, "course": 0.8, "date": 0.9, "time": 0.85 },
      "sourceSpan": "kumpulin laporan modul 3 jumat depan jam 12 mlm"
    }
  ]
}
```

Server kemudian menambahkan: `id`, `dueAt` (UTC), `allDay`, `needsReview`, `reviewReasons[]`.

## 2. Masukan ke model

| Field | Contoh | Keterangan |
|-------|--------|------------|
| `clientNow` | `2026-12-07T14:05:00+07:00` | waktu perangkat saat menangkap |
| `timezone` | `Asia/Jakarta` | |
| `weekdayToday` | `Senin` | eksplisit agar model tak salah hitung hari |
| `type` | `text \| voice \| photo` | |
| `content` | teks / audio / gambar | |
| `userCourses` *(opsional, Fase 1.5)* | `["Basis Data", "PBO", ...]` | dari tugas sebelumnya, bantu normalisasi singkatan matkul |

## 3. Prompt sistem (draf v1 — disimpan di `functions/src/extract/prompts/v1.md`)

```
Kamu adalah asisten yang mengekstrak TUGAS dan TENGGAT dari pesan mahasiswa Indonesia.

Waktu sekarang: {clientNow} ({weekdayToday}), zona {timezone}.

Aturan:
1. Ekstrak hanya hal yang harus DIKERJAKAN/DIKUMPULKAN/DIHADIRI dengan batas waktu
   (tugas, kuis, ujian, presentasi, pengumpulan, asistensi). Abaikan salam, basa-basi,
   dan info tanpa tindakan.
2. Satu pesan bisa berisi beberapa tugas — pisahkan.
3. "title": singkat (≤ 8 kata), berbahasa Indonesia, diawali kata benda/kerja yang jelas.
   Jangan masukkan tanggal ke judul.
4. "course": nama mata kuliah jika disebut atau tersirat kuat; selain itu null.
5. Tanggal relatif dihitung dari waktu sekarang:
   - "besok" = +1 hari, "lusa" = +2 hari.
   - "<hari> ini" = minggu berjalan; "<hari> depan" = hari itu pada minggu berikutnya.
   - Nama hari tanpa keterangan = kemunculan TERDEKAT di masa depan (bukan hari ini,
     kecuali disebut "hari ini").
   - Tanggal tanpa tahun = kemunculan terdekat di masa depan.
6. Jam:
   - "jam 12 malam" / "24.00" = 23:59 pada tanggal yang disebut (bukan hari berikutnya).
   - "jam 12 siang" = 12:00. "pagi" 05–10, "siang" 11–14, "sore" 15–18, "malam" 19–23.
   - "sebelum kelas" / "saat kuliah" tanpa jam → dueTime null.
   - Jika tidak ada jam → dueTime null.
7. Jika ragu, isi field dengan tebakan terbaik dan berikan confidence rendah (< 0.7).
   Jika tidak ada petunjuk sama sekali, isi null.
8. "sourceSpan": kutip bagian teks asli yang menjadi dasar tugas.
9. Jika tidak ada tugas, kembalikan "tasks": [].
10. Untuk suara: isi "transcript" dengan transkrip lengkap dalam bahasa aslinya.
    Untuk foto: isi "ocrText" dengan teks yang terbaca.
Keluarkan HANYA JSON sesuai skema.
```

Beberapa contoh *few-shot* (3–5) disisipkan setelah aturan; dipilih dari set uji tapi **tidak** dari set evaluasi akhir (hindari bocoran).

## 4. Pasca-pemrosesan deterministik (server)

1. **Validasi skema**; gagal → retry 1x dengan pesan "perbaiki JSON"; gagal lagi → `AI_BAD_OUTPUT`.
2. **Hitung ulang tanggal relatif** dari `dateExpression` dengan parser rule-based kecil (besok, lusa, nama hari, "depan", tanggal + nama bulan Indonesia). Jika hasil parser ≠ hasil model → pakai hasil parser bila parser yakin, turunkan `confidence.date` ke 0,5, tambahkan `reviewReasons: ["tanggal_ambigu"]`.
3. **Tenggat di masa lalu** → `needsReview`, reason `tanggal_lewat` (mungkin maksudnya tahun depan / salah baca).
4. **Jam kosong** → `dueTime = 23:59`, `allDay = true`, reason `jam_tidak_disebut`.
5. `needsReview = true` bila ada confidence tanggal/jam < 0,7 atau field wajib kosong.
6. Batasi maks **10** usulan per input.
7. Konversi ke `dueAt` UTC memakai `timezone` pengguna.

## 5. Contoh kasus uji (cuplikan dari set evaluasi)

Asumsi sekarang = **Senin, 7 Des 2026, 14.05 WIB**.

| # | Input | Harapan |
|---|-------|---------|
| 1 | "Guys tugas PBO modul 4 dikumpul jumat jam 23.59 di classroom ya" | 1 tugas · "Tugas modul 4" · PBO · 2026-12-11 · 23:59 |
| 2 | "kuis basdat besok pagi jam 7, materi normalisasi" | "Kuis normalisasi" · Basis Data · 2026-12-08 · 07:00 |
| 3 | "Laprak dikumpulin paling lambat lusa jam 12 mlm" | "Laporan praktikum" · null · 2026-12-09 · 23:59 |
| 4 | "UTS Statistika 15/12, kuis Kalkulus rabu depan" | 2 tugas · 2026-12-15 (jam null→23:59, review) · 2026-12-16 (review) |
| 5 | "Halo semua, terima kasih atas kehadirannya hari ini 🙏" | `tasks: []` |
| 6 | "Presentasi kelompok minggu depan" | 1 tugas · tanggal ambigu → review |
| 7 | Foto papan tulis: "TUGAS 2 — Deadline: 20 Des 2026 pukul 10.00" | 2026-12-20 · 10:00 |
| 8 | Suara: "eh jangan lupa asistensi PKM kamis jam dua siang" | 2026-12-10 · 14:00 |

## 6. Set evaluasi & metrik

| Item | Ketentuan |
|------|-----------|
| Ukuran | **≥ 100 sampel** (BP) → target 150: 70 teks WA, 40 foto (pengumuman, slide, papan tulis, tulisan tangan), 40 suara |
| Sumber | Pesan dikumpulkan dari tim & relawan **dengan izin**, nama/nomor dianonimkan; plus sampel sintetis |
| Label | Dua anotator; perbedaan diselesaikan diskusi |
| Lokasi | `eval/dataset/*.jsonl` (tidak berisi data pribadi asli) |
| Runner | `npm run eval -- --model <id> --prompt v1` → laporan markdown + CSV |

| Metrik | Definisi | Target MVP |
|--------|----------|------------|
| **Akurasi tanggal+jam** | % tugas yang `dueAt`-nya tepat (± 0 menit; jam null dihitung benar bila label juga null) | **≥ 90%** |
| Recall tugas | % tugas berlabel yang terdeteksi | ≥ 90% |
| Presisi tugas | % usulan yang memang tugas | ≥ 85% |
| Akurasi mata kuliah | exact/alias match | ≥ 80% |
| Kalibrasi review | % kesalahan tanggal yang **sudah ditandai** `needsReview` | ≥ 80% (kesalahan tanpa tanda = paling berbahaya) |
| Latensi p95 | teks / media | ≤ 6 dtk / ≤ 10 dtk |
| Biaya rata-rata | Rp per ekstraksi | ≤ Rp5 teks, ≤ Rp15 media |

**Gerbang rilis:** perubahan prompt/model hanya boleh di-*deploy* bila semua metrik ≥ versi produksi saat ini (regresi diblok di CI).

## 7. Pengendalian biaya

- Model kelas ringan sebagai default; model lebih kuat hanya sebagai *fallback* bila JSON invalid 2x (dibatasi Remote Config).
- Audio dikompres mono 16 kHz; foto ≤ 1.600 px.
- Tidak memanggil AI ulang bila pengguna hanya mengubah field di Tinjau Hasil.
- Re-ekstrak dengan `captureId` sama dalam 10 menit tidak memotong kuota (FR-16), tapi dibatasi 3x.
- *Fair use* Pro: 300 ekstraksi/bulan *(usulan, uji saat beta)*; lewat itu → model lebih murah / antre.
- Pantau `tokensIn/Out` per capture; dashboard biaya harian.
- **Risiko harga**: BP mencatat kemungkinan tarif model Flash naik pada 1 Januari 2027 → evaluasi 2 model alternatif sejak sprint 3 agar adaptor siap pindah.

## 8. Privasi AI

- Pilih endpoint/tier berbayar yang menyatakan **data tidak dipakai untuk melatih model** (cek ToS penyedia saat memilih).
- Hanya kirim konten yang ditangkap pengguna — tanpa nama/email.
- Data koreksi pengguna (US-7.1) dipakai untuk memperbaiki **prompt & set uji internal**, hanya dengan persetujuan eksplisit.
