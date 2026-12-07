# Panduan Setup Pengembangan

## 1. Alat yang dibutuhkan

| Alat | Versi | Catatan |
|------|-------|---------|
| Flutter | **3.50.2** (dipin di `app/pubspec.yaml`) | `flutter --version` |
| Node.js | 22 | untuk Cloud Functions & Firebase CLI |
| Java | 21 | emulator Firestore/Storage |
| Android Studio + SDK | terbaru | emulator Android atau HP fisik |
| Firebase CLI | ikut `functions/` devDependencies (`npx firebase`) | atau pasang global |
| FlutterFire CLI | `dart pub global activate flutterfire_cli` | hanya untuk menghubungkan project sungguhan |

## 2. Mode emulator (default untuk pengembangan harian)

Tidak butuh akun/project Firebase. Project `demo-nots` berjalan sepenuhnya lokal.

```bash
scripts/dev-emulators.sh
```

```bash
cd app && flutter run --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATOR=true
```

- Emulator Android mengakses laptop lewat `10.0.2.2` (bawaan).
- HP fisik: tambahkan `--dart-define=EMULATOR_HOST=192.168.x.x` (IP laptop) dan pastikan satu Wi-Fi.
- Login: tombol **"Masuk sebagai penguji (emulator)"** — Auth emulator menerima token Google palsu.
- Trigger `onUserCreate` ikut jalan → cek dokumen `users/{uid}` di http://localhost:4000/firestore.

## 3. Checklist Sprint 0 — konsol (dikerjakan manual, sekali)

### Firebase / Google Cloud (CTO)
- [ ] Buat 3 project: `nots-dev`, `nots-staging`, `nots-prod` (ID boleh beda — sesuaikan `.firebaserc` & `scripts/flutterfire-configure.sh`)
- [ ] Aktifkan **Blaze plan** (Functions butuh billing) + **budget alert** Rp2 juta/bln di 50/80/100% (NFR-32)
- [ ] Firestore: buat database di **`asia-southeast2` (Jakarta)** — ⚠️ lokasi tidak bisa diubah setelah dibuat (ADR-09)
- [ ] Storage: bucket default di `asia-southeast2`
- [ ] Authentication → Sign-in method → aktifkan **Google**
- [ ] App Check → daftarkan Play Integrity (dipakai mulai Sprint 4)
- [ ] IAM: hanya CEO & CTO sebagai Owner di `nots-prod`, 2FA wajib (docs/10 §5)

### Hubungkan app (per flavor)
```bash
scripts/flutterfire-configure.sh dev
```
- [ ] Tambahkan **SHA-1** keystore debug (dan rilis, nanti) di Firebase Console → Project settings → app Android:
  ```bash
  keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
  ```
- [ ] Ambil **Web client ID** (Firebase Console → Authentication → Google → Web SDK configuration) lalu jalankan:
  ```bash
  cd app && flutter run --flavor dev -t lib/main_dev.dart --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com
  ```
- [ ] Deploy rules & functions ke dev:
  ```bash
  npx --prefix functions firebase deploy --project dev --only firestore,storage,functions
  ```

### Google Play Console (CEO)
- [ ] Daftar akun developer (lihat keputusan D-11: pribadi vs organisasi/D-U-N-S)
- [ ] Buat app `id.nots.app` (prod) — staging diuji lewat internal/closed testing

### GitHub
- [ ] Buat repo privat, push monorepo ini
- [ ] Branch protection `main`: wajib PR + CI hijau (job `App (Flutter)` & `Backend`)
- [ ] GitHub Projects untuk backlog (pakai template issue *User story*)

## 4. Signing rilis (Sprint 8)

Buat keystore sekali dan simpan di password manager tim (jangan di repo):

```bash
keytool -genkey -v -keystore ~/nots-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Lalu buat `app/android/key.properties` (sudah di-*gitignore*):

```properties
storeFile=/home/kamu/nots-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Aktifkan **Play App Signing** di Play Console. Untuk CI, keystore disimpan sebagai GitHub Secret (base64) — ditambahkan saat workflow rilis dibuat.

## 5. AI ekstraksi (Sprint 4)

### Penyedia AI di backend
`functions/src/ai/select.ts` memilih penyedia dari env:

| Env | Nilai | Keterangan |
|-----|-------|------------|
| `AI_PROVIDER` | `gemini` (default produksi) · `heuristic` (default emulator) | `heuristic` = aturan sederhana tanpa AI, hanya untuk demo/test |
| `AI_MODEL` | default `gemini-2.5-flash-lite` | **cek ketersediaan & harga model** sebelum deploy |
| `VERTEX_LOCATION` | default `asia-southeast1` | region Vertex AI |

Isi di `functions/.env.<projectId>` (di-*gitignore*). Produksi memakai **Vertex AI** dengan akun layanan Functions — tanpa API key:
- [ ] Aktifkan Vertex AI API di project; beri peran **Vertex AI User** ke akun layanan Functions.
- [ ] App Check: daftarkan **Play Integrity** (prod) dan **token debug** per HP penguji untuk flavor dev/staging (Logcat mencetak token saat app pertama jalan).

Di emulator, `extractTasks` otomatis memakai penyedia heuristik dan App Check tidak diwajibkan, jadi alur AI bisa dicoba tanpa kredensial.

### Menjalankan evaluasi

```bash
cd functions && npm run eval -- --provider heuristic --split all
```

```bash
cd functions && GEMINI_API_KEY=... npm run eval -- --provider gemini --model gemini-2.5-flash-lite
```

Opsi biaya: `--price-in`, `--price-out` (USD per 1 juta token, dari halaman harga resmi) dan `--usd-idr`. Laporan `.md/.csv/.json` masuk `eval/reports/` (di-*gitignore*).

Gerbang regresi: simpan metrik versi produksi di `eval/baseline.json` (salin blok `metrics` dari laporan `.json`), lalu tambahkan `--baseline ../eval/baseline.json`. CI menjalankan ini otomatis bila secret repo `GEMINI_API_KEY` ada.

## 6. Konvensi

- **Branch:** `feat/US-1.1-login-google`, `fix/…`, `chore/…`, `docs/…`
- **Commit:** [Conventional Commits](https://www.conventionalcommits.org/id/) — `feat(app): login Google (US-1.1)`
- **PR:** wajib isi template (Definition of Done); 1 reviewer bila ada; squash merge.
- **Kode:** bahasa Inggris untuk identifier, bahasa Indonesia untuk teks UI & komentar penjelas bisnis.
- **Rules:** setiap perubahan `firestore.rules`/`storage.rules` wajib disertai test di `functions/test/rules/`.
