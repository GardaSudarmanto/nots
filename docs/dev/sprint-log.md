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

## Sprint 4 — AI teks ✅ (kode) · ⏳ (baseline model)

Selesai: callable `extractTasks` (teks) & `getQuota`, pipeline ekstraksi, kuota, App Check, runner eval, klien Dart.

Desain:
- **Adaptor AI** (`functions/src/ai/`): antarmuka `AiProvider`; `GeminiProvider` (Vertex AI di produksi, API key untuk eval lokal), `HeuristicProvider` (aturan, tanpa AI — default di emulator agar alur bisa didemokan tanpa kredensial), `ScriptedProvider` (test). Model diganti lewat env `AI_MODEL` tanpa ubah kode.
- **Pipeline** (`functions/src/extract/pipeline.ts`): prompt v1 (+3 few-shot, 2 dari split `fewshot`, 1 sintetis; test memastikan tidak ada sampel `eval` yang bocor) → structured output JSON → validasi **zod** (retry 1x dengan pesan perbaikan → `AI_BAD_OUTPUT`) → pasca-pemrosesan.
- **Parser tanggal/jam Indonesia** rule-based: besok/lusa, nama hari (+ ini/depan/lalu), "minggu depan" (tak pasti), dd/mm(/yyyy), "21 Desember 2026", jam angka & kata ("jam dua siang", "setengah tiga sore"), "jam 12 malam"/"24.00" → 23.59. Dipakai untuk **memeriksa** hasil model: bila beda, pakai parser + tandai `tanggal_ambigu`.
- **"<hari> depan" selalu ditandai ambigu** (D-08), ditafsirkan sebagai minggu kalender berikutnya (Senin awal minggu).
- **Jam tidak disebut** → 23.59 sepanjang hari + `needsReview` (mengikuti contoh dok 06 §5 #4).
- **Kuota:** dipotong di transaksi Firestore sebelum memanggil AI, dikembalikan bila gagal (menggantikan field `reserved` di draf dok 05 — reservasi bisa "nyangkut" bila fungsi crash). Rate limit 10/menit di dokumen usage yang sama. Panggilan ulang dengan teks sama → hasil lama (idempoten). Bulan kuota dari jam **server**.
- **App Check** wajib kecuali di emulator. App: Play Integrity / App Attest (prod), debug provider (dev/staging).
- **Log** hanya metrik (token, latensi, jumlah usulan, uid ter-hash) — isi pesan tidak pernah dicatat (NFR-24).
- **Runner eval** `npm run eval`: akurasi tanggal+jam, recall, presisi, akurasi matkul (dengan alias), kalibrasi review, latensi p95, token & biaya (bila harga diisi). Gerbang regresi terhadap `eval/baseline.json`; job CI `eval` jalan bila secret `GEMINI_API_KEY` ada.
- **Klien Dart** (`app/lib/data/extraction/`): `FunctionsExtractionRepository`, model `ExtractionResult`/`ExtractionProposal`, pemetaan error → pesan UI. Layar dibangun di Sprint 5.

Belum / risiko:
- **Baseline akurasi model sungguhan belum diukur** — sesi pengembangan tidak punya kredensial Gemini/Vertex. Jalankan `npm run eval -- --provider gemini` lalu simpan `eval/baseline.json`. Gerbang M2 (biaya ≤ Rp5/ekstraksi) juga butuh harga resmi model.
- **Dataset baru 8 sampel.** Penyedia heuristik mendapat 100% tanggal di sampel ini karena parser ditulis sambil melihat sampel yang sama — **angka ini tidak bermakna**. Kumpulkan ≥ 70 teks WA dulu sebelum mengiterasi prompt di S5.
- Perbandingan ≥ 2 model (D-02) belum — adaptor sudah siap.
- Model default `gemini-2.5-flash-lite` perlu dicek ketersediaan & harganya saat deploy.
- iOS: App Attest butuh *entitlement* di Xcode (belum, iOS di bulan 8–9).
- Test emulator kini menjalankan `npm run build` dulu (emulator Functions memuat `lib/`).

## Sprint 5 — Konfirmasi end-to-end ✅ (alur) · ⏳ (akurasi prompt)

Selesai: US-2.1 (Tangkap teks), US-3.1 (tinjau & ubah), US-3.2 (pilihan pengingat), US-3.3 (setujui & jadwalkan), US-3.4 (tenggat tanpa jam).

Alur: tab Buat → **Teks** → tempel (tombol Tempel / ketik) → **Ekstrak dan tinjau** → "AI menganalisis…" → **Tinjau Hasil** → **Setujui dan jadwalkan** → Daftar + toast "N pengingat dijadwalkan 🎉".

Keputusan implementasi:
- **Sesi tangkap** (`captureProvider`) hidup lintas layar Tangkap & Tinjau dan memegang `captureId`. "Ubah teks" lalu ekstrak lagi memakai `captureId` yang sama → re-extract gratis ≤ 10 menit (FR-16). Sesi baru tiap kali dibuka dari tab Buat dan setelah disetujui.
- **Logika tinjau murni** (`domain/review_logic.dart`): usulan → `ProposalDraft` yang bisa diedit. "Perlu dicek" hilang per alasan saat pengguna menanganinya sendiri (pilih tanggal → alasan tanggal selesai; pilih jam → "Jam tidak disebut" selesai). Setujui aktif bila semua yang dicentang punya judul & tanggal yang belum lewat.
- **Pilihan pengingat global** untuk semua usulan (1 hari / 3 jam / 1 jam; default 1 hari + 3 jam). Per tugas, pengingat yang sudah lewat otomatis dilewati; chip yang tidak berlaku untuk usulan mana pun dinonaktifkan dengan keterangan.
- Tugas hasil AI disimpan dengan `source: text`, `captureId`, `aiAssisted: true` (rules sudah mengizinkan; ditambah test kontrak).
- Offline: AI butuh internet → pesan "Butuh internet… Isi manual bisa offline" + tombol **Isi manual saja**. Setelah usulan ada, menyetujui tetap offline-first (tersimpan lokal, notifikasi langsung terjadwal).
- Kuota habis → pesan + sisa kuota, tanpa "Coba lagi"; AI sibuk/offline → "Coba lagi". 0 usulan → "Tidak ketemu tugas di pesan ini" + **Isi manual** / **Ubah teks**.
- Kartu menampilkan kutipan teks asal (`sourceSpan`) dan ada panel **Teks asli** agar pengguna bisa mencocokkan.

Ditemukan lewat test: `ListView` tidak membangun tombol di luar layar (diganti `SingleChildScrollView`); `PopScope` mengubah provider saat rute dibongkar `context.go` (dipindah ke layar Tangkap setelah `push` kembali).

Belum:
- **Iterasi prompt sampai akurasi ≥ 85% belum dilakukan** — masih menunggu kredensial Gemini/Vertex dan dataset ≥ 70 teks (lihat Sprint 4). Alur bisa dicoba penuh di emulator (penyedia heuristik).
- Target "alur lengkap teks < 30 dtk" perlu diukur di HP nyata dengan model sungguhan.
- "Hasil AI salah?" (US-7.1) di Sprint 9; pilihan pengingat "Kustom" (Should) belum.
- Pengingat bawaan belum dibaca dari profil (`defaultReminderOffsets`) — sama seperti form manual.

## Sprint 6 — Share + Foto ✅ (kode) · ⏳ (uji perangkat)

Selesai: US-2.3 (Tangkap foto), US-2.4 (Bagikan ke NOTS), FR-13.

Alur:
- **Foto:** tab Buat → **Foto** (atau segmen Foto di layar Tangkap) → **Ambil foto** / **Pilih dari galeri** → "Membaca foto…" (kompres + OCR) → pratinjau gambar, chip "N tanggal terdeteksi", kolom **Teks terdeteksi** yang bisa diedit → **Tinjau hasil** → unggah ke Storage → ekstraksi → Tinjau Hasil → Setujui.
- **Share teks:** WhatsApp/LMS → Bagikan → NOTS → layar **Dibagikan ke NOTS** ("NOTS hanya membaca pesan yang kamu bagikan.") → **Lanjut ke konfirmasi** → Tinjau Hasil, atau **Batalkan impor** → kembali ke Daftar tanpa menyimpan.
- **Share gambar:** langsung ke layar Foto (judul "Dibagikan ke NOTS", catatan privasi, tombol Batalkan impor).
- **Belum login:** share disimpan di `pendingShareProvider`, pengguna masuk dulu, lalu impor dilanjutkan otomatis.

Keputusan implementasi:
- **Kompresi di perangkat** (`data/media/media.dart`, `package:image` di isolate): orientasi EXIF diterapkan, sisi terpanjang ≤ 1.600 px, JPEG q80 (turun ke q55 bila masih > 3 MB). Diunggah ke `captures/{uid}/{captureId}.jpg`.
- **OCR perangkat hanya pratinjau** (ML Kit, ADR-05). Ekstraksi final membaca **gambarnya** di server (Gemini multimodal); teks OCR perangkat dikirim sebagai `ocrHint` dan hanya dipakai penyedia heuristik (emulator). Akibatnya **edit pada teks pratinjau sebelum ekstraksi pertama tidak memengaruhi hasil model sungguhan** — setelah Tinjau Hasil, "kembali" menampilkan teks hasil baca server; edit di sana lalu ekstrak ulang memakai teks (re-extract gratis, `captureId` sama, tanpa unggah ulang).
- **Teks kosong tetap bisa dikirim:** bila OCR perangkat tidak membaca apa pun, tampil "Tidak ada teks yang terbaca. Coba foto lebih dekat atau ketik manual." tetapi tombol tetap aktif karena model server bisa membaca lebih baik.
- **Layar share tidak langsung mengekstrak** (penyimpangan kecil dari draf alur): AI baru dipanggil saat pengguna menekan "Lanjut ke konfirmasi" → share yang dibatalkan tidak memotong kuota.
- `source` tugas: `text` / `share_text` / `photo` / `share_image` sesuai jenis & asal sesi.
- Unggah gagal → pesan offline + "Coba lagi"; path yang sudah terunggah disimpan sehingga "Coba lagi" tidak mengunggah ulang.
- Android: intent filter `SEND` untuk `text/plain` dan `image/*`, `launchMode="singleTask"` (syarat `receive_sharing_intent`). iOS: izin kamera/galeri ditambahkan; **Share Extension iOS belum** (butuh target Xcode + App Group, dijadwalkan bersama rilis iOS).

Backend: lihat docs/07 (`type: "photo"`). Validasi media sebelum memotong kuota; idempotensi foto memakai kunci `media:<path>`.

Belum / risiko:
- **Belum diuji di HP nyata:** kamera, ML Kit, share dari WhatsApp (cold start & saat app terbuka), emulator Storage dari HP.
- **Akurasi baca foto model sungguhan belum diukur** — dataset eval belum punya sampel foto; masih menunggu kredensial Gemini (lihat S4).
- Unggahan yang batal di tengah (pengguna keluar layar setelah unggah) meninggalkan file di Storage sampai `purgeExpiredMedia` (S7) — fungsi itu perlu juga membersihkan file tanpa capture.

## Sprint 7 — Suara + kuota UI ✅ (kode) · ⏳ (uji perangkat)

Selesai: US-2.2 (Tangkap suara), US-6.1 (kuota terlihat & kuota habis), US-4.2 (Cari), `purgeExpiredMedia`.

Alur suara: tab Buat → **Suara** (atau segmen Suara) → tombol mikrofon → gelombang suara + "0:42 / 2:00" → **Berhenti** (otomatis di 2:00) → "Mentranskrip…" (unggah + AI) → **Transkrip** bisa diedit → **Tinjau hasil ekstraksi** → Tinjau Hasil → Setujui.

Keputusan implementasi:
- **Transkripsi di server, satu panggilan dengan ekstraksi** (ADR-04), bukan STT di perangkat: merekam dan STT perangkat bersamaan berebut mikrofon di Android, dan STT bawaan butuh Google app/online juga. Konsekuensinya **transkrip baru muncul setelah rekaman diproses, dan 1 kuota terpotong saat itu** (bukan saat "Tinjau hasil"). Tinjau tanpa mengubah transkrip tidak memanggil AI lagi; transkrip yang diedit → ekstrak ulang dari teks (gratis ≤ 10 menit, tanpa unggah ulang).
- Format rekaman AAC-LC `.m4a` (`audio/mp4`), 16 kHz mono 32 kbps (≈ 0,5 MB per 2 menit). `record` v7 tidak punya AAC-ADTS; Vertex/Gemini menerima `audio/mp4` — **perlu dicek di model sungguhan** (bila ditolak, ganti ke `audio/aac` via konversi atau `wav` 16 kHz ≈ 3,8 MB/2 mnt, yang melebihi batas 3 MB).
- Izin mikrofon: ditolak → pesan + "Izinkan mikrofon"; ditolak permanen → "Buka pengaturan" (`permission_handler`); "Pakai Teks" selalu ada. Android `RECORD_AUDIO`, iOS `NSMicrophoneUsageDescription` (iOS juga butuh makro `PERMISSION_MICROPHONE=1` di Podfile saat target iOS disiapkan).
- Suara tanpa ucapan jelas → "Suara tidak terdengar jelas. Rekam ulang atau ketik manual di sini." — kolom transkrip tetap bisa diisi lalu diekstrak.
- **Kuota (US-6.1):** tab Buat menampilkan "Sisa N dari 30 bulan ini" (dari ekstraksi terakhir atau `getQuota`, tarik untuk menyegarkan). Habis → kartu "Kuota AI bulan ini (30x) sudah terpakai semua. Kembali penuh 1 Januari…", opsi Teks/Suara/Foto nonaktif ("kuota habis"), **Tulis manual** tetap aktif. Share saat kuota habis → pesan kuota habis di layar share (tanpa Coba lagi). Ekstraksi ke-31 ditolak server (`QUOTA_EXCEEDED`, test integrasi). Tawaran Pro menyusul S12.
- **Cari (US-4.2):** kolom cari di Daftar membuka layar Cari. Pencarian di perangkat atas tugas yang sudah termuat (jalan offline): semua kata harus cocok di judul, matkul, catatan, atau **teks sumber**; tanpa beda huruf besar/aksen. Hasil aktif (tenggat terdekat) lalu selesai.
- Field baru tugas **`sourceSnippet`** (≤ 500, `sourceSpan` usulan AI) — penyimpangan kecil dari dok 05 yang hanya menyebut `searchText`: `searchText` saja tidak cukup karena dihitung ulang saat tugas diedit sehingga potongan sumber akan hilang. Rules + test kontrak diperbarui. Detail tugas menampilkan "Dari pesan / Dari foto / Dari rekaman".
- **`purgeExpiredMedia`** (harian 03.00 WIB): sapu `captures/` berdasarkan umur file (> 30 hari), termasuk unggahan yatim dari S6; dokumen capture diberi `storagePath: null` + `mediaDeletedAt`, teks OCR/transkrip tetap (D-07 opsi a). Deploy butuh Cloud Scheduler API aktif.

Ditemukan lewat test: menunggu `cancel()` stream level mikrofon bisa menahan proses berhenti merekam — sekarang tidak ditunggu.

Belum / risiko:
- **Belum diuji di HP nyata:** perekaman, izin mikrofon (termasuk "jangan tanya lagi"), kualitas transkrip bahasa Indonesia informal/campur bahasa daerah.
- **Akurasi transkrip & ekstraksi suara belum diukur** — dataset eval belum punya sampel suara (target 40, dok 06); masih menunggu kredensial Gemini.
- Emulator: penyedia heuristik tidak bisa mendengar → transkrip kosong; ketik transkrip untuk mencoba sisa alur.
- Pencarian lintas teks lengkap capture (bukan hanya potongan) = fitur Pro, belum.

## Sprint 8 — Pengaturan & kepatuhan ✅ (kode) · ⏳ (akurasi, closed testing)

Selesai: US-1.3 (panduan baterai), US-1.4 (hapus akun), FR-44 (ekspor data), persetujuan Kebijakan Privasi (docs/10 §2), analitik (docs/11), Crashlytics, US-W.1 (landing), US-W.2 (Kebijakan Privasi & Syarat), golden tests.

Alur:
- **Hapus akun:** Pengaturan → Hapus akun → dialog 1 ("tidak bisa dibatalkan", saran ekspor dulu) → dialog 2 (ketik `HAPUS`, tombol "Hapus permanen" baru aktif bila cocok) → `deleteAccount` → batalkan semua notifikasi lokal → tandai cache Firestore dibersihkan → keluar ke Selamat Datang. Gagal (offline) → pesan, tetap masuk.
- **Ekspor:** Pengaturan → Ekspor data saya → `exportData` → file `nots-data-YYYY-MM-DD.json` → lembar bagikan sistem.
- **Baterai:** Pengaturan → "Agar pengingat tidak telat" (peringatan bila merek agresif & NOTS masih dibatasi) → langkah per merek (Xiaomi/Redmi/POCO, OPPO, realme, vivo/iQOO, Samsung, Huawei/Honor, Infinix/Tecno/itel, umum) + tombol **Buka pengaturan baterai** dan **Buka "Mulai otomatis"** (merek yang punya). Status dibaca ulang saat kembali dari pengaturan.
- **Persetujuan:** tombol masuk aktif setelah kotak "Saya setuju dengan Syarat dan Kebijakan Privasi…" dicentang. Versi disimpan di perangkat, lalu `ConsentHost` menyalinnya ke `users/{uid}.consents` begitu `onUserCreate` membuat dokumen. Akun lama / versi kebijakan naik → dialog Setuju/Keluar.
- **Privasi & data:** sakelar "Statistik & laporan crash" (perangkat) dan "Bantu tingkatkan AI" (`consents.aiImprovement`), tautan Kebijakan Privasi & Syarat.

Keputusan implementasi:
- **Tanpa izin `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`** — kebijakan Google Play membatasinya untuk app pengingat. App hanya membuka layar sistem (`ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`, cadangan info aplikasi) dan layar "Mulai otomatis" merek lewat `MethodChannel id.nots/battery` di `MainActivity`; status dari `PowerManager.isIgnoringBatteryOptimizations`.
- **`exportData` mengembalikan JSON langsung**, bukan signed URL (docs/07).
- **Cache lokal setelah hapus akun:** Firestore hanya bisa `clearPersistence()` sebelum dipakai, jadi dibersihkan saat app dibuka berikutnya (`clear_cache_on_start`). Sampai saat itu data lama masih di penyimpanan app (tidak terlihat karena sudah keluar).
- **Analitik:** semua event lewat `Analytics` (lib/data/telemetry) dengan parameter metadata saja — test memastikan judul/matkul tidak ikut terkirim. Terpasang: `sign_up`/`login`, `notif_permission_result`, `capture_started`, `extraction_completed`/`_failed`, `review_field_edited` (dihitung dari usulan vs hasil setujui), `reminder_scheduled`, `first_reminder_scheduled` (sekali per perangkat), `notif_action` (ketukan saat app hidup), `task_completed`, `quota_exhausted`, `data_exported`. Bool dikirim 1/0 (GA4 tidak punya tipe bool). Emulator: tidak mengirim apa pun, hanya mencetak `[analytics] …` di konsol.
- **Crashlytics:** `FlutterError.onError` + `PlatformDispatcher.onError` (fatal), gagal tulis tugas & ekstraksi tak terduga (non-fatal). Plugin Gradle `com.google.firebase.crashlytics` dipasang (build ID wajib, tanpa itu SDK native crash saat start); unggah mapping R8 hanya aktif bila ada `google-services.json`.
- **Tautan kebijakan** = `https://<projectId>.web.app/privasi` sampai domain dibeli (`--dart-define=SITE_URL=…`).
- **Situs statis tanpa build step** (bukan Astro) — 5 halaman, CSS/JS kecil, tanpa font eksternal; LCP lokal ~0,3 dtk. GA4 hanya dimuat bila `GA_ID` diisi. Halaman `/hapus-akun` memenuhi syarat Google Play (URL web permintaan hapus akun).
- **Build release kini diverifikasi** (Android SDK di environment cloud): `flutter build apk --release --flavor prod` sempat gagal di R8 karena plugin ML Kit mereferensikan pengenal teks Cina/Jepang/Korea/Devanagari yang tidak dipasang (bug sejak S6, belum pernah ketahuan) → `android/app/proguard-rules.pro` dengan `-dontwarn`. APK release lolos cek alignment 16 KB.
- **Golden tests** (`test/golden`, tag `golden`): Selamat Datang, Daftar, Pengaturan, Panduan baterai. Hanya dibandingkan di Linux (CI); perbarui dengan `flutter test --update-goldens test/golden`.

Belum / risiko:
- **Akurasi ≥ 90% belum diukur** — butuh kunci Gemini (atau Vertex) dan dataset eval ≥ 70 teks (saat ini 8). Ini gerbang M3.
- **Closed testing (staging) belum** — butuh project Firebase sungguhan (`flutterfire configure` → `google-services.json`), akun Play Console, dan URL kebijakan online.
- Dokumen hukum masih **draf**: isian nama badan usaha, alamat, email kontak, usia minimum (17+/18+) harus dilengkapi; perlu tinjauan konsultan (docs/10 §6).
- `notif_action` dari tombol notifikasi saat app di latar (isolate terpisah) belum tercatat; `reminder_fired` belum.
- Layar "Mulai otomatis" merek: nama kelas berbeda antarversi OS — perlu dicek di HP nyata; bila tidak ketemu, app menampilkan pesan dan pengguna mengikuti langkah teks.
- Hapus akun tidak meminta login ulang (re-auth); dua konfirmasi dianggap cukup untuk MVP.
