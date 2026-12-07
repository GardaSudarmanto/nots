import { deleteApp, initializeApp, type App } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

/**
 * Integrasi: Auth emulator → trigger onUserCreate (Functions emulator) →
 * Firestore emulator. Dijalankan via `npm run test:emulator`, yang mengisi
 * FIREBASE_AUTH_EMULATOR_HOST & FIRESTORE_EMULATOR_HOST.
 */
let app: App;

beforeAll(() => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error("Jalankan lewat `npm run test:emulator`.");
  }
  // Harus sama dengan project yang dipakai emulator (--project demo-nots).
  app = initializeApp({ projectId: "demo-nots" }, "integration");
});

afterAll(async () => {
  await deleteApp(app);
});

async function waitForDoc(path: string, timeoutMs = 15_000) {
  const db = getFirestore(app);
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    const snap = await db.doc(path).get();
    if (snap.exists) return snap;
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`Dokumen ${path} tidak muncul dalam ${timeoutMs} ms`);
}

describe("onUserCreate (FR-02)", () => {
  it("membuat users/{uid} dengan paket free saat akun baru dibuat", async () => {
    const user = await getAuth(app).createUser({
      email: `naya+${Date.now()}@contoh.nots.id`,
      displayName: "Naya Penguji",
    });

    const snap = await waitForDoc(`users/${user.uid}`);
    const data = snap.data()!;

    expect(data.plan).toBe("free");
    expect(data.displayName).toBe("Naya Penguji");
    expect(data.timezone).toBe("Asia/Jakarta");
    expect(data.defaultReminderOffsets).toEqual([1440, 180]);
    expect(data.createdAt).toBeDefined();
  });
});
