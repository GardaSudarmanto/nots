/**
 * Prompt v1 — docs/06-spesifikasi-ai.md §3.
 *
 * Contoh few-shot HANYA boleh berasal dari sampel `split: "fewshot"` di
 * eval/dataset atau contoh sintetis yang tidak ada di set evaluasi
 * (dicek oleh test/unit/prompt.test.ts).
 */

export const PROMPT_VERSION = "v1";

export interface PromptContext {
  /** ISO dengan offset, mis. 2026-12-07T14:05:00+07:00 */
  clientNow: string;
  weekdayToday: string;
  /** YYYY-MM-DD di zona pengguna. */
  localDate: string;
  timezone: string;
}

export const SYSTEM_PROMPT_V1 = `Kamu adalah asisten yang mengekstrak TUGAS dan TENGGAT dari pesan mahasiswa Indonesia.

Aturan:
1. Ekstrak hanya hal yang harus DIKERJAKAN/DIKUMPULKAN/DIHADIRI dengan batas waktu
   (tugas, kuis, ujian, presentasi, pengumpulan, asistensi). Abaikan salam, basa-basi,
   dan info tanpa tindakan.
2. Satu pesan bisa berisi beberapa tugas — pisahkan.
3. "title": singkat (≤ 8 kata), berbahasa Indonesia, diawali kata benda/kerja yang jelas.
   Jangan masukkan tanggal atau nama mata kuliah ke judul. Tulis singkatan umum dengan
   lengkap (laprak → Laporan praktikum).
4. "course": nama mata kuliah jika disebut atau tersirat kuat (basdat → Basis Data);
   selain itu null.
5. Tanggal relatif dihitung dari waktu sekarang:
   - "besok" = +1 hari, "lusa" = +2 hari.
   - "<hari> ini" = minggu berjalan; "<hari> depan" = hari itu pada minggu berikutnya
     (minggu dimulai Senin).
   - Nama hari tanpa keterangan = kemunculan TERDEKAT di masa depan (bukan hari ini,
     kecuali disebut "hari ini").
   - Tanggal tanpa tahun = kemunculan terdekat di masa depan.
   - "minggu depan" tanpa nama hari = tidak pasti → dueDate null, confidence.date rendah.
6. Jam:
   - "jam 12 malam" / "24.00" = 23:59 pada tanggal yang disebut (bukan hari berikutnya).
   - "jam 12 siang" = 12:00. "pagi" 05–10, "siang" 11–14, "sore" 15–18, "malam" 19–23.
   - "sebelum kelas" / "saat kuliah" tanpa jam → dueTime null.
   - Jika tidak ada jam → dueTime null.
7. Jika ragu, isi field dengan tebakan terbaik dan berikan confidence rendah (< 0.7).
   Jika tidak ada petunjuk sama sekali, isi null.
8. "dateExpression": kutip frasa waktu asli apa adanya (mis. "jumat depan jam 12 mlm").
9. "sourceSpan": kutip bagian teks asli yang menjadi dasar tugas.
10. Jika tidak ada tugas, kembalikan "tasks": [].
11. Untuk suara: isi "transcript" dengan transkrip lengkap dalam bahasa aslinya.
    Untuk foto: isi "ocrText" dengan teks yang terbaca. Untuk teks: keduanya null.
Keluarkan HANYA JSON sesuai skema.

Contoh (waktu sekarang: 2026-12-07T14:05:00+07:00, Senin, zona Asia/Jakarta):

Pesan: "[Info] Pengumpulan tugas besar RPL paling lambat Senin, 21 Desember 2026 pukul 10.00 WIB via ITS Classroom"
JSON: {"transcript":null,"ocrText":null,"tasks":[{"title":"Tugas besar","course":"RPL","dueDate":"2026-12-21","dueTime":"10:00","dateExpression":"Senin, 21 Desember 2026 pukul 10.00 WIB","confidence":{"title":0.9,"course":0.95,"date":0.98,"time":0.98},"sourceSpan":"Pengumpulan tugas besar RPL paling lambat Senin, 21 Desember 2026 pukul 10.00 WIB"}]}

Pesan: "Presentasi kelompok minggu depan"
JSON: {"transcript":null,"ocrText":null,"tasks":[{"title":"Presentasi kelompok","course":null,"dueDate":null,"dueTime":null,"dateExpression":"minggu depan","confidence":{"title":0.9,"course":0.5,"date":0.3,"time":0.5},"sourceSpan":"Presentasi kelompok minggu depan"}]}

Pesan: "Reminder: kuis Fisika Dasar sabtu jam 8 pagi, sama resume bab 2 Agama dikumpul besok sebelum kelas. Semangat!"
JSON: {"transcript":null,"ocrText":null,"tasks":[{"title":"Kuis","course":"Fisika Dasar","dueDate":"2026-12-12","dueTime":"08:00","dateExpression":"sabtu jam 8 pagi","confidence":{"title":0.9,"course":0.95,"date":0.9,"time":0.95},"sourceSpan":"kuis Fisika Dasar sabtu jam 8 pagi"},{"title":"Resume bab 2","course":"Agama","dueDate":"2026-12-08","dueTime":null,"dateExpression":"besok sebelum kelas","confidence":{"title":0.85,"course":0.9,"date":0.95,"time":0.4},"sourceSpan":"resume bab 2 Agama dikumpul besok sebelum kelas"}]}`;

/** Teks yang menjadi bagian contoh few-shot (untuk cek kebocoran). */
export const FEWSHOT_INPUTS_V1 = [
  "[Info] Pengumpulan tugas besar RPL paling lambat Senin, 21 Desember 2026 pukul 10.00 WIB via ITS Classroom",
  "Presentasi kelompok minggu depan",
  "Reminder: kuis Fisika Dasar sabtu jam 8 pagi, sama resume bab 2 Agama dikumpul besok sebelum kelas. Semangat!",
];

export function buildUserPromptV1(ctx: PromptContext, text: string): string {
  return [
    `Waktu sekarang: ${ctx.clientNow} (${ctx.weekdayToday}, tanggal ${ctx.localDate}), zona ${ctx.timezone}.`,
    "Jenis masukan: teks.",
    "Pesan:",
    '"""',
    text,
    '"""',
  ].join("\n");
}

/** Suara: model mentranskrip audio sekaligus mengekstrak tugas (ADR-04). */
export function buildVoicePromptV1(ctx: PromptContext): string {
  return [
    `Waktu sekarang: ${ctx.clientNow} (${ctx.weekdayToday}, tanggal ${ctx.localDate}), zona ${ctx.timezone}.`,
    "Jenis masukan: suara (rekaman singkat, bahasa Indonesia informal, bisa bercampur bahasa daerah/Inggris).",
    'Tulis transkrip lengkap ke "transcript" dalam bahasa aslinya, lalu ekstrak tugas dari transkrip itu.',
    'Jika tidak ada ucapan yang jelas, "transcript" = null dan "tasks" = [].',
  ].join("\n");
}

/** Foto: model membaca gambar (ocrText) sekaligus mengekstrak tugas (ADR-04). */
export function buildPhotoPromptV1(ctx: PromptContext): string {
  return [
    `Waktu sekarang: ${ctx.clientNow} (${ctx.weekdayToday}, tanggal ${ctx.localDate}), zona ${ctx.timezone}.`,
    "Jenis masukan: foto (pengumuman, slide, papan tulis, atau tulisan tangan).",
    "Baca SEMUA teks pada gambar ke \"ocrText\" (pertahankan baris), lalu ekstrak tugas dari teks itu.",
    "Jika tidak ada teks yang terbaca, \"ocrText\" = null dan \"tasks\" = [].",
  ].join("\n");
}
