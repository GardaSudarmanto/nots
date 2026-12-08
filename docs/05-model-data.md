# 05 — Model Data (Cloud Firestore) & Security Rules

Semua waktu disimpan sebagai **Firestore Timestamp (UTC)**. Zona waktu pengguna disimpan terpisah untuk tampilan & rekonsiliasi.

## 1. Diagram entitas

```mermaid
erDiagram
  USER ||--o{ TASK : memiliki
  USER ||--o{ CAPTURE : membuat
  USER ||--o{ USAGE_MONTH : kuota
  USER ||--o{ DEVICE : login_di
  CAPTURE ||--o{ TASK : menghasilkan
  USER ||--o{ FEEDBACK : mengirim
```

## 2. Koleksi

### `users/{uid}`
| Field | Tipe | Keterangan |
|-------|------|------------|
| `displayName` | string | dari Google |
| `email` | string | |
| `photoUrl` | string? | |
| `timezone` | string | IANA, mis. `Asia/Jakarta` |
| `plan` | `"free" \| "pro" \| "org"` | **hanya ditulis backend** |
| `planExpiresAt` | timestamp? | backend |
| `defaultReminderOffsets` | number[] | menit, default `[1440, 180]` |
| `university` | string? | opsional, untuk segmentasi |
| `consents` | map | `{ privacyVersion, acceptedAt, aiImprovement: bool }` — ditulis klien: centang di Selamat Datang → disalin setelah `onUserCreate` membuat dokumen; versi lama → dialog persetujuan ulang *(S8)* |
| `createdAt` / `updatedAt` | timestamp | |

### `users/{uid}/tasks/{taskId}`
| Field | Tipe | Keterangan |
|-------|------|------------|
| `title` | string (≤ 140) | |
| `course` | string? (≤ 80) | mata kuliah |
| `notes` | string? (≤ 2.000) | |
| `dueAt` | timestamp | tenggat absolut |
| `allDay` | bool | true bila jam tidak diketahui → tampil "23.59" |
| `reminders` | `{offsetMin: number, fireAt: timestamp, snoozedUntil?: timestamp}[]` | maks 5 |
| `status` | `"active" \| "done" \| "deleted"` | soft delete 30 hari |
| `source` | `"text" \| "voice" \| "photo" \| "share_text" \| "share_image" \| "manual"` | untuk analitik |
| `captureId` | string? | relasi ke capture |
| `aiAssisted` | bool | |
| `aiEdited` | map? | field mana yang diubah pengguna dari usulan AI (untuk ukur akurasi) — `{title: bool, course: bool, date: bool, time: bool}` |
| `sourceSnippet` | string? (≤ 500) | potongan teks asal usulan AI (`sourceSpan`); tampil di detail "Dari pesan/foto/rekaman" & ikut dicari *(S7)* |
| `searchText` | string | lowercase, tanpa aksen: title + course + notes + sourceSnippet |
| `completedAt` | timestamp? | |
| `createdAt` / `updatedAt` | timestamp | |

### `users/{uid}/captures/{captureId}`
| Field | Tipe | Keterangan |
|-------|------|------------|
| `type` | `"text" \| "voice" \| "photo"` | |
| `origin` | `"in_app" \| "share"` | |
| `sourceText` | string | teks asli / transkrip / OCR (setelah diedit pengguna) |
| `storagePath` | string? | `captures/{uid}/{captureId}.m4a|jpg` |
| `mediaExpiresAt` | timestamp? | untuk penghapusan otomatis (FR-41) |
| `proposals` | array | snapshot keluaran AI (lihat dok 06) |
| `model` | string | id model + versi prompt, mis. `flash-lite@prompt-v3` |
| `tokensIn` / `tokensOut` | number | |
| `latencyMs` | number | |
| `status` | `"pending" \| "done" \| "failed"` | |
| `extractCount` / `charged` | number / bool | re-extract gratis ≤ 10 menit, maks 3x (FR-16) |
| `createdAt` | timestamp | |

> Catatan privasi: `sourceText` milik pengguna dan dihapus bersama akun. Log server **tidak** menyimpan isinya.

### `users/{uid}/usage/{yyyy-MM}`  *(backend-only)*
| Field | Tipe |
|-------|------|
| `extractions` | number — dipotong di transaksi **sebelum** memanggil AI, dikembalikan bila gagal (tidak ada reservasi yang bisa "nyangkut") |
| `limit` | number (30 untuk free; nilai *fair use* untuk pro) |
| `windowStartMs` / `windowCount` | number — jendela *rate limit* 10/menit |
| `updatedAt` | timestamp |

### `users/{uid}/devices/{installationId}`
| Field | Tipe |
|-------|------|
| `fcmToken` | string |
| `platform` | `"android" \| "ios"` |
| `appVersion` | string |
| `lastSeenAt` | timestamp |

### `users/{uid}/feedback/{id}`
`{ captureId, kind: "ai_wrong" | "survey", payload, createdAt }` — dibuat hanya bila `consents.aiImprovement = true` (untuk `ai_wrong`).

### Fase berikutnya (rancang sekarang, bangun nanti)
- `subscriptions/{purchaseToken}` — status Play Billing (backend-only).
- `orgs/{orgId}`, `orgs/{orgId}/members/{uid}`, `orgs/{orgId}/tasks/{taskId}` — paket Organisasi (≤ 20 anggota).

## 3. Indeks komposit

| Koleksi | Field | Untuk |
|---------|-------|-------|
| `tasks` | `status ASC, dueAt ASC` | daftar aktif terurut tenggat |
| `tasks` | `status ASC, completedAt DESC` | tab Selesai |
| `captures` | `mediaExpiresAt ASC` (collection group) | job pembersihan media |

## 4. Security Rules

> **Versi berlaku:** [`/firestore.rules`](../firestore.rules) dan [`/storage.rules`](../storage.rules), diuji oleh `functions/test/rules/` (27 kasus). Implementasi lebih ketat dari draf di bawah: update profil memakai *allowlist* field, tugas divalidasi skema penuh (field wajib + tidak boleh ada field liar), dan path yang tidak disebut ditolak.

Draf awal (untuk referensi):

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    function signedIn() { return request.auth != null; }
    function isOwner(uid) { return signedIn() && request.auth.uid == uid; }

    match /users/{uid} {
      allow read: if isOwner(uid);
      // klien boleh ubah field profil tertentu saja
      allow update: if isOwner(uid)
        && !request.resource.data.diff(resource.data).affectedKeys()
             .hasAny(['plan', 'planExpiresAt', 'email', 'createdAt']);
      allow create, delete: if false; // dibuat/dihapus oleh backend

      match /tasks/{taskId} {
        allow read, delete: if isOwner(uid);
        allow create, update: if isOwner(uid)
          && request.resource.data.title is string
          && request.resource.data.title.size() > 0
          && request.resource.data.title.size() <= 140
          && request.resource.data.dueAt is timestamp
          && request.resource.data.reminders.size() <= 5
          && request.resource.data.status in ['active', 'done', 'deleted'];
      }
      match /captures/{id}  { allow read: if isOwner(uid); allow write: if false; }
      match /usage/{month}  { allow read: if isOwner(uid); allow write: if false; }
      match /devices/{id}   { allow read, write: if isOwner(uid); }
      match /feedback/{id}  { allow create: if isOwner(uid); allow read, update, delete: if false; }
    }
  }
}
```

```js
// storage.rules
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /captures/{uid}/{file} {
      allow read: if request.auth != null && request.auth.uid == uid;
      allow create: if request.auth != null && request.auth.uid == uid
        && request.resource.size < 3 * 1024 * 1024
        && request.resource.contentType.matches('audio/.*|image/.*');
      allow update, delete: if false;
    }
  }
}
```

Rules diuji dengan **Firebase Emulator + `@firebase/rules-unit-testing`** di CI (dok 09).

## 5. Estimasi volume & biaya (bulan 12, 4.000 MAU)

| Item | Asumsi | Perkiraan |
|------|--------|-----------|
| Ekstraksi | 40/MAU/bulan → 160.000 | biaya AI ≈ Rp2–8 per ekstraksi → **≤ Rp1 juta/bulan** |
| Firestore reads | ±300/MAU/hari | masih di sekitar kuota gratis–rendah |
| Storage | media dihapus ≤ 30 hari | < 5 GB |
| Functions | 160.000 invokasi | sebagian besar di tier gratis |

Sesuai asumsi BP: Rp400/MAU → Rp1,6 juta/bulan untuk 4.000 MAU. Plafon alert awal: **Rp2 juta/bulan**.
