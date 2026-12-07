# 07 — Kontrak API (Cloud Functions)

Semua endpoint adalah **Callable Functions (v2)** di region `asia-southeast2`, wajib Firebase Auth + **App Check**. Operasi CRUD tugas dilakukan klien langsung ke Firestore (dibatasi Security Rules), bukan lewat API.

Konvensi error: `HttpsError(code, message, details: { reason })`. `reason` dipakai klien untuk memilih teks UI.

---

## `extractTasks`

Ekstraksi usulan tugas dari teks, suara, atau foto.

**Request**
```ts
{
  captureId: string;            // UUID v4 dari klien (idempotensi)
  type: "text" | "voice" | "photo";
  origin: "in_app" | "share";
  text?: string;                // wajib bila type=text, atau teks hasil edit transkrip/OCR (re-extract)
  storagePath?: string;         // wajib bila type=voice|photo dan bukan re-extract
  clientNow: string;            // ISO 8601 dengan offset
  timezone: string;             // IANA
  promptVersion?: string;       // diabaikan di prod; untuk eksperimen internal
}
```

**Response 200**
```ts
{
  captureId: string;
  sourceText: string;           // teks / transcript / ocrText
  proposals: Array<{
    id: string;
    title: string | null;
    course: string | null;
    dueAt: string | null;       // ISO UTC
    allDay: boolean;
    confidence: { title: number; course: number; date: number; time: number };
    needsReview: boolean;
    reviewReasons: Array<"tanggal_ambigu" | "jam_tidak_disebut" | "tanggal_lewat" | "keyakinan_rendah" | "field_kosong">;
    sourceSpan: string | null;
  }>;
  quota: { used: number; limit: number; resetsAt: string };
}
```

**Error**
| code | reason | Kapan | UI |
|------|--------|-------|----|
| `invalid-argument` | `TEXT_TOO_SHORT` / `TEXT_TOO_LONG` / `BAD_MEDIA` | validasi | pesan spesifik |
| `resource-exhausted` | `QUOTA_EXCEEDED` | kuota bulanan habis | jalur manual (+ tawaran Pro) |
| `resource-exhausted` | `RATE_LIMITED` | > 10/menit | "Pelan-pelan dulu ya" |
| `unavailable` | `AI_UNAVAILABLE` | penyedia & fallback gagal | "AI lagi sibuk, coba lagi / isi manual" |
| `internal` | `AI_BAD_OUTPUT` | JSON invalid setelah retry | sama seperti di atas |
| `unauthenticated` / `failed-precondition` | `APP_CHECK` | | minta update aplikasi |

**Perilaku** *(implementasi: `functions/src/extract/extractTasks.ts`)*
- Idempoten per `captureId`: panggilan ulang dengan **teks sama** setelah selesai → hasil lama dikembalikan tanpa memanggil AI. Teks berbeda ≤ 10 menit = re-extract (tidak memotong kuota, maks 3x).
- Kuota dipotong di transaksi sebelum memanggil AI dan dikembalikan bila AI gagal. Bulan kuota dihitung dari jam **server** di zona pengguna.
- `QUOTA_EXCEEDED` membawa `details.quota` agar UI bisa menampilkan sisa & tanggal reset.
- **Foto (S6):** `storagePath` harus `captures/{uid}/{captureId}.(jpg|jpeg|png|webp)` milik pemanggil. Gambar diunduh & divalidasi (image/*, ≤ 3 MB) **sebelum** kuota dipotong; pelanggaran → `BAD_MEDIA`. Gambar dikirim ke model (multimodal) yang mengembalikan `ocrText` → `sourceText`. Opsional `ocrHint` (OCR perangkat, maks 10.000 karakter) hanya dipakai penyedia heuristik di emulator. Capture menyimpan `storagePath` + `mediaExpiresAt` (+30 hari, dihapus `purgeExpiredMedia` di S7).
- Re-extract foto = `type: "photo"` + `text` (teks OCR yang diedit) dengan `captureId` sama, tanpa unggah ulang.
- `voice` → `BAD_MEDIA` sampai S7.
- Timeout fungsi 60 dtk; timeout panggilan model 20 dtk.
- Menulis `users/{uid}/captures/{captureId}`.

---

## `getQuota`
**Request** `{}` → **Response** `{ used, limit, plan, resetsAt }`
*(Bisa juga dibaca langsung dari `users/{uid}/usage/{yyyy-MM}`; fungsi ini untuk kasus dokumen belum ada.)*

---

## `deleteAccount`
**Request** `{ confirm: "HAPUS" }` → **Response** `{ ok: true }`
Menghapus Firestore `users/{uid}` (rekursif), Storage `captures/{uid}/`, lalu akun Auth. Dicatat di log audit (uid hash + waktu saja).

## `exportData` *(Should)*
**Request** `{}` → **Response** `{ url: string, expiresAt: string }` — signed URL file JSON, berlaku 1 jam.

---

## Trigger & job terjadwal (bukan callable)

| Nama | Pemicu | Fungsi |
|------|--------|--------|
| `onUserCreate` | Auth user created | buat `users/{uid}` default, `plan=free` |
| `purgeExpiredMedia` | Scheduler harian 03.00 WIB | hapus file Storage dengan `mediaExpiresAt < now` |
| `purgeDeletedTasks` | Scheduler harian | hapus permanen tugas `status=deleted` > 30 hari |
| `notifyDevicesOnTaskChange` *(Should)* | Firestore write `tasks/*` | silent FCM ke perangkat lain milik pengguna → rekonsiliasi |
| `costDailyReport` | Scheduler harian | agregasi token & biaya → log metrik / Slack/Email tim |

## Pasca-beta: Billing

| Nama | Tipe | Fungsi |
|------|------|--------|
| `verifyPurchase` | callable | verifikasi `purchaseToken` ke Google Play Developer API, set `plan=pro` |
| `playRtdn` | Pub/Sub (Real-time Developer Notifications) | perpanjangan, pembatalan, refund → update `plan` |

## Contoh klien (Dart)

```dart
final res = await FirebaseFunctions.instanceFor(region: 'asia-southeast2')
    .httpsCallable('extractTasks', options: HttpsCallableOptions(timeout: const Duration(seconds: 30)))
    .call({
      'captureId': captureId,
      'type': 'text',
      'origin': 'share',
      'text': sharedText,
      'clientNow': DateTime.now().toIso8601WithOffset(),
      'timezone': await FlutterTimezone.getLocalTimezone(),
    });
```
