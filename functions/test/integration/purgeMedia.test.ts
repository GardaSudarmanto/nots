import { randomUUID } from "node:crypto";

import { deleteApp, initializeApp, type App } from "firebase-admin/app";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

import { purgeMedia } from "../../src/media/purgeExpiredMedia";

/** Integrasi: penyapuan media di emulator Storage + Firestore. */
let admin: App;

beforeAll(() => {
  if (!process.env.FIREBASE_STORAGE_EMULATOR_HOST) throw new Error("Jalankan lewat `npm run test:emulator`.");
  admin = initializeApp({ projectId: "demo-nots", storageBucket: "demo-nots.appspot.com" }, "purge-int");
});

afterAll(() => deleteApp(admin));

describe("purgeExpiredMedia (S7)", () => {
  it("hapus media > 30 hari, tandai capture, sapu unggahan yatim", async () => {
    const bucket = getStorage(admin).bucket();
    const db = getFirestore(admin);
    const uid = `u-${randomUUID()}`;
    const withCapture = randomUUID();
    const orphan = randomUUID();
    const pathA = `captures/${uid}/${withCapture}.jpg`;
    const pathB = `captures/${uid}/${orphan}.aac`;
    await bucket.file(pathA).save(Buffer.from([1]), { contentType: "image/jpeg" });
    await bucket.file(pathB).save(Buffer.from([2]), { contentType: "audio/aac" });
    await db.doc(`users/${uid}/captures/${withCapture}`).set({
      type: "photo",
      sourceText: "TUGAS 2",
      storagePath: pathA,
      mediaExpiresAt: Timestamp.now(),
    });

    // Hari ini: file baru → tidak dihapus.
    const today = await purgeMedia({ now: new Date(), bucket, db });
    expect(today.deleted).toBe(0);
    expect((await bucket.file(pathA).exists())[0]).toBe(true);

    // 31 hari lagi: keduanya kedaluwarsa.
    const later = await purgeMedia({
      now: new Date(Date.now() + 31 * 86_400_000),
      bucket,
      db,
    });
    expect(later.deleted).toBeGreaterThanOrEqual(2);
    expect(later.errors).toBe(0);
    expect((await bucket.file(pathA).exists())[0]).toBe(false);
    expect((await bucket.file(pathB).exists())[0]).toBe(false);

    const capture = await db.doc(`users/${uid}/captures/${withCapture}`).get();
    expect(capture.get("storagePath")).toBeNull();
    expect(capture.get("mediaDeletedAt")).toBeTruthy();
    // Teks hasil OCR tetap disimpan (D-07).
    expect(capture.get("sourceText")).toBe("TUGAS 2");
    // Unggahan yatim tidak membuat dokumen baru.
    expect((await db.doc(`users/${uid}/captures/${orphan}`).get()).exists).toBe(false);
  });
});
