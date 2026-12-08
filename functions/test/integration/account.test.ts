import { randomUUID } from "node:crypto";

import { deleteApp as deleteAdminApp, initializeApp as initAdmin, type App } from "firebase-admin/app";
import { getAuth as adminAuth } from "firebase-admin/auth";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { deleteApp, initializeApp, type FirebaseApp } from "firebase/app";
import { connectAuthEmulator, getAuth, signInWithEmailAndPassword } from "firebase/auth";
import { connectFunctionsEmulator, getFunctions, httpsCallable } from "firebase/functions";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

/**
 * Integrasi S8: klien → callable `exportData` & `deleteAccount` di Functions
 * emulator → Firestore/Storage/Auth emulator.
 */
let admin: App;
const clients: FirebaseApp[] = [];

beforeAll(() => {
  if (!process.env.FIREBASE_STORAGE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error("Jalankan lewat `npm run test:emulator`.");
  }
  admin = initAdmin({ projectId: "demo-nots", storageBucket: "demo-nots.appspot.com" }, "account-int");
});

afterAll(async () => {
  await Promise.all(clients.map((c) => deleteApp(c)));
  await deleteAdminApp(admin);
});

/** Buat pengguna + data contoh, kembalikan callable yang sudah login. */
async function seededUser() {
  const email = `akun+${randomUUID()}@contoh.nots.id`;
  const { uid } = await adminAuth(admin).createUser({ email, password: "rahasia123" });
  const db = getFirestore(admin);
  await db.doc(`users/${uid}`).set({ displayName: "Naya", plan: "free", createdAt: Timestamp.now() });
  await db.doc(`users/${uid}/tasks/t1`).set({
    title: "Laporan Praktikum",
    dueAt: Timestamp.fromDate(new Date("2026-12-10T16:59:00Z")),
    searchText: "laporan praktikum",
    status: "active",
  });
  await db.doc(`users/${uid}/captures/c1`).set({ type: "photo", sourceText: "TUGAS 2", storagePath: `captures/${uid}/c1.jpg` });
  await db.doc(`users/${uid}/devices/d1`).set({ fcmToken: "rahasia-token", platform: "android" });
  await getStorage(admin).bucket().file(`captures/${uid}/c1.jpg`).save(Buffer.from([1]), { contentType: "image/jpeg" });

  const client = initializeApp({ projectId: "demo-nots", apiKey: "demo-key" }, `account-${uid}`);
  clients.push(client);
  const auth = getAuth(client);
  connectAuthEmulator(auth, `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`, { disableWarnings: true });
  await signInWithEmailAndPassword(auth, email, "rahasia123");
  const functions = getFunctions(client, "asia-southeast2");
  connectFunctionsEmulator(functions, "127.0.0.1", 5001);
  return { uid, functions };
}

describe("exportData (FR-44)", () => {
  it("mengembalikan JSON berisi profil, tugas, capture; tanpa token FCM & searchText", async () => {
    const { functions } = await seededUser();
    const res = await httpsCallable(functions, "exportData")({});
    const body = res.data as { fileName: string; json: string };
    expect(body.fileName).toMatch(/^nots-data-\d{4}-\d{2}-\d{2}\.json$/);
    const data = JSON.parse(body.json);
    expect(data.format).toBe("nots-export");
    expect(data.profile.displayName).toBe("Naya");
    expect(data.tasks).toHaveLength(1);
    expect(data.tasks[0].title).toBe("Laporan Praktikum");
    expect(data.tasks[0].dueAt).toBe("2026-12-10T16:59:00.000Z");
    expect(data.tasks[0].searchText).toBeUndefined();
    expect(data.captures[0].sourceText).toBe("TUGAS 2");
    expect(data.devices[0].platform).toBe("android");
    expect(body.json).not.toContain("rahasia-token");
  });
});

describe("deleteAccount (US-1.4)", () => {
  it("menolak tanpa kata konfirmasi", async () => {
    const { uid, functions } = await seededUser();
    await expect(httpsCallable(functions, "deleteAccount")({ confirm: "hapus" })).rejects.toMatchObject({
      code: "functions/invalid-argument",
      details: { reason: "CONFIRM" },
    });
    expect((await getFirestore(admin).doc(`users/${uid}`).get()).exists).toBe(true);
  });

  it("menghapus Firestore (rekursif), Storage, dan akun Auth", async () => {
    const { uid, functions } = await seededUser();
    const res = await httpsCallable(functions, "deleteAccount")({ confirm: "HAPUS" });
    expect(res.data).toEqual({ ok: true });

    const db = getFirestore(admin);
    expect((await db.doc(`users/${uid}`).get()).exists).toBe(false);
    expect((await db.collection(`users/${uid}/tasks`).get()).size).toBe(0);
    expect((await db.collection(`users/${uid}/captures`).get()).size).toBe(0);
    expect((await db.collection(`users/${uid}/devices`).get()).size).toBe(0);
    const [files] = await getStorage(admin).bucket().getFiles({ prefix: `captures/${uid}/` });
    expect(files).toHaveLength(0);
    await expect(adminAuth(admin).getUser(uid)).rejects.toMatchObject({ code: "auth/user-not-found" });
  });
});
