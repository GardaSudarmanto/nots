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

## Sprint 3 — Notifikasi ✅ (kode) · ⏳ (uji perangkat)

Selesai: US-1.2 (pre-prompt izin), US-5.1 (pengingat muncul tepat waktu), US-5.2 (Tunda/Selesai dari notifikasi), FR-22/23 (rekonsiliasi).

Desain:
- **`planNotifications` (fungsi murni)** menentukan notifikasi yang *seharusnya* ada; **`ReminderScheduler.reconcile`** menyamakan dengan yang terjadwal di perangkat: batalkan yang basi/berubah/milik akun lain, jadwalkan yang kurang, biarkan yang sudah benar. Idempoten dan dijalankan berurutan. Dipicu saat daftar tugas berubah (termasuk dari perangkat lain), app kembali ke depan, dan login. Keluar akun → semua notifikasi dihapus.
- **ID notifikasi deterministik** per (tugas, offset) dengan FNV-1a — `String.hashCode` Dart tidak stabil antar-proses. **Jangan ubah fungsi ini** tanpa migrasi (notifikasi lama tak bisa dibatalkan).
- **Jadwal dalam UTC** (instan absolut): pindah zona waktu tidak menggeser tenggat. Teks "Besok 23.59" dihitung relatif terhadap waktu notifikasi berbunyi.
- Maks. **60** notifikasi terdekat (batas iOS 64); sisanya terjadwal pada rekonsiliasi berikutnya.
- **Payload JSON v1** membawa `uid`, `taskId`, `offsetMin`, `fireAt`, `flavor`, `emulator` → handler latar belakang (app tertutup) bisa inisialisasi Firebase yang benar tanpa state lain.
- **Tunda 1 jam** disimpan sebagai `reminders[].snoozedUntil` (sinkron ke perangkat lain) dan langsung dijadwal ulang lokal tanpa menunggu server. **Selesai** → `status: done` + batalkan semua notifikasi tugas itu. Tulis dari latar ditunggu maks. 3 detik (SDK native sudah menyimpannya di cache lokal).
- **Alarm tepat (D-05):** dipakai bila diizinkan; jika tidak, *inexact* + banner kuning "Pengingat bisa telat beberapa menit" dengan tombol izinkan.
- **Pre-prompt izin hanya sekali** (disimpan di `SharedPreferences`), muncul saat pertama menyimpan tugas berpengingat. Setelah itu: banner merah di Daftar + bagian Notifikasi di Pengaturan (buka pengaturan sistem bila ditolak permanen).
- Ketukan notifikasi → buka detail tugas, termasuk saat app dibuka dari kondisi tertutup (menunggu status login dulu agar tidak tertimpa redirect).
- Pengaturan punya **"Kirim notifikasi uji"** dan **"Uji pengingat 2 menit lagi"** untuk matriks uji perangkat (dok 09 §3).
- Android: desugaring, izin `POST_NOTIFICATIONS`/`SCHEDULE_EXACT_ALARM`/`RECEIVE_BOOT_COMPLETED`, receiver plugin (termasuk boot & update app), ikon status bar `ic_stat_nots`. iOS: registrant untuk engine latar + delegate `UNUserNotificationCenter`.

Ditemukan lewat test: bottom sheet pre-prompt overflow di layar pendek (→ bisa di-scroll); ketukan notifikasi saat cold start tertimpa redirect splash (→ ditunda sampai login diketahui).

Belum diverifikasi (butuh HP nyata — build APK hanya di CI):
- Demo sprint: notifikasi berbunyi dalam **mode pesawat** dan **setelah restart HP**.
- Tombol Tunda/Selesai saat app benar-benar tertutup (isolate latar + Firebase).
- Perilaku di Xiaomi/Oppo/Vivo (penghemat baterai agresif) — panduan baterai masuk Sprint 8.
- iOS sama sekali belum dibuild.

Utang teknis:
- Notifikasi H-1 untuk tugas "sepanjang hari" berbunyi 23.59 hari sebelumnya — pertimbangkan jam pagi (masuk D-baru bila perlu).
- Tidak ada *channel* terpisah untuk ringkasan harian (Sprint 7).
