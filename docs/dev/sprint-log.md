# Sprint Log

Catatan singkat per sprint: apa yang selesai, keputusan kecil yang diambil saat implementasi, dan utang teknis. Keputusan besar tetap di [13-keputusan-terbuka.md](../13-keputusan-terbuka.md).

## Sprint 1 — Fondasi ✅

- Flutter 3.50.2 dipin di `app/pubspec.yaml`; flavor Android `dev`/`staging`/`prod`.
- Mode emulator (`--dart-define=USE_EMULATOR=true`) + tombol "Masuk sebagai penguji" agar bisa demo tanpa project Firebase.
- `onUserCreate` memakai trigger Auth **generasi 1** (v2 hanya punya blocking function yang butuh Identity Platform).
- Rules memakai *allowlist* field (lebih ketat dari draf dok 05).
- Ditemukan lewat test: overflow layar Selamat Datang di layar pendek (diperbaiki → bisa di-scroll); token `warning` `#B45309` gagal kontras di atas mint → `#A34A06`.

## Sprint 2 — Data & daftar ✅

Selesai: US-2.5 (buat manual), US-4.1 (daftar & filter), US-4.3 (detail, edit, hapus, tandai selesai).

Keputusan implementasi:
- **Offline-first:** repository tidak menunggu konfirmasi server (`Future` tulis Firestore baru selesai saat online). Perubahan langsung tampil dari cache lokal; kartu menampilkan ikon awan-coret bila belum tersinkron. Kegagalan sinkron (mis. ditolak rules) masuk `onWriteError` → `debugPrint` dulu, **Crashlytics di Sprint 8**.
- **Waktu tulis** `createdAt`/`updatedAt` memakai jam perangkat, bukan `serverTimestamp`, agar konsisten saat offline.
- **Filter:** "Hari ini" dan "7 hari" ikut menampilkan tugas **terlambat** agar tidak terlupakan. Ditambah chip **"Selesai"** (FR-30).
- **Default form:** besok, tanpa jam (23.59), pengingat 1 hari + 3 jam — cukup ketik judul lalu simpan. Pengingat yang waktunya sudah lewat dinonaktifkan dan tidak disimpan.
- Setelah menyimpan, filter otomatis pindah ke yang memuat tugas baru (mis. "Besok").
- Hapus = *soft delete* (`status: deleted`) + snackbar **Urungkan**; hal yang sama untuk tandai selesai.
- Toast sementara "Tugas disimpan 🎉" — berubah jadi "Pengingat dijadwalkan" setelah notifikasi aktif (Sprint 3).
- Rules divalidasi juga untuk `aiAssisted`, `captureId`, `completedAt`, `createdAt`, `updatedAt`; ditambah test **kontrak app ↔ rules** yang memakai bentuk dokumen persis seperti ditulis app.

Utang teknis / belum:
- Pencarian masih nonaktif (Sprint 7). `searchText` sudah ditulis sejak sekarang.
- `defaultReminderOffsets` dari profil pengguna belum dibaca — form memakai konstanta `[1440, 180]`.
- Job backend `purgeDeletedTasks` (hapus permanen > 30 hari) belum dibuat.
- Belum ada test di perangkat nyata untuk perilaku offline (Firestore asli) — masuk matriks uji Sprint 3.
