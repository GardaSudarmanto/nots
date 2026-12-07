# Set Evaluasi AI Ekstraksi

Spesifikasi lengkap: [docs/06-spesifikasi-ai.md](../docs/06-spesifikasi-ai.md) §5–6.

## Status

- **Sprint 4 ✅:** runner `npm run eval` (di `functions/eval/`), laporan markdown/CSV/JSON, gerbang regresi di CI. Cara pakai: [docs/dev/setup.md §5](../docs/dev/setup.md).
- **Belum:** dataset baru **8 sampel** teks (target ≥ 150: 70 teks WA, 40 foto, 40 suara). Angka eval belum bermakna sampai dataset terkumpul — **prioritas tim sebelum Sprint 5**.
- **Belum:** baseline dengan model sungguhan (butuh kredensial Gemini/Vertex) → `eval/baseline.json`.

## Format `dataset/*.jsonl`

Satu baris = satu sampel. Lihat [dataset/contoh.jsonl](dataset/contoh.jsonl).

| Field | Wajib | Keterangan |
|-------|-------|------------|
| `id` | ✔ | unik, mis. `wa-0001`, `foto-0012`, `suara-0003` |
| `type` | ✔ | `text` \| `photo` \| `voice` |
| `input` | ✔ | teks untuk `text`; path relatif file untuk `photo`/`voice` (`media/...`) |
| `clientNow` | ✔ | ISO 8601 dengan offset — waktu "sekarang" untuk kasus ini |
| `timezone` | ✔ | IANA |
| `expected` | ✔ | array tugas: `title` (acuan, dinilai longgar), `course`, `dueDate`, `dueTime` (null = tidak disebut) |
| `split` | ✔ | `fewshot` (boleh dipakai di prompt) \| `eval` (TIDAK boleh masuk prompt) |
| `tags` | | mis. `relatif`, `jam-12-malam`, `multi-tugas`, `tanpa-tugas`, `tulisan-tangan` |
| `notes` | | catatan anotator bila ambigu |

## Aturan pengumpulan data (privasi — docs/10)

1. Minta izin pemilik pesan/foto/suara; jelaskan dipakai untuk menguji NOTS.
2. **Anonimkan** nama orang, nomor HP, NIM, tautan pribadi sebelum disimpan.
3. Foto: potong/blur wajah dan informasi pribadi.
4. Jangan commit media asli yang belum dianonimkan. Folder `media/` di-*gitignore*;
   simpan media di Drive tim sampai siap.
5. Dua anotator per sampel; beda pendapat → diskusi, catat di `notes`.
