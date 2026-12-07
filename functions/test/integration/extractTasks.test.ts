import { randomUUID } from "node:crypto";

import { deleteApp as deleteAdminApp, initializeApp as initAdmin, type App } from "firebase-admin/app";
import { getAuth as adminAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { deleteApp, initializeApp, type FirebaseApp } from "firebase/app";
import { connectAuthEmulator, getAuth, signInWithEmailAndPassword } from "firebase/auth";
import { connectFunctionsEmulator, type Functions, getFunctions, httpsCallable } from "firebase/functions";
import { afterAll, beforeAll, describe, expect, it } from "vitest";

import { monthKey, startOfNextMonthUtc } from "../../src/extract/dates";

/**
 * Integrasi: klien → callable `extractTasks` di Functions emulator (penyedia
 * heuristik, tanpa AI sungguhan) → Firestore emulator.
 */
let admin: App;
let client: FirebaseApp;
let functions: Functions;
let uid: string;

const NOW = "2026-12-07T14:05:00+07:00";

beforeAll(async () => {
  if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error("Jalankan lewat `npm run test:emulator`.");
  }
  admin = initAdmin({ projectId: "demo-nots", storageBucket: "demo-nots.appspot.com" }, "extract-int");
  const email = `extract+${Date.now()}@contoh.nots.id`;
  const user = await adminAuth(admin).createUser({ email, password: "rahasia123" });
  uid = user.uid;

  client = initializeApp({ projectId: "demo-nots", apiKey: "demo-key" }, "extract-client");
  const auth = getAuth(client);
  connectAuthEmulator(auth, `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`, { disableWarnings: true });
  await signInWithEmailAndPassword(auth, email, "rahasia123");
  functions = getFunctions(client, "asia-southeast2");
  connectFunctionsEmulator(functions, "127.0.0.1", 5001);
});

afterAll(async () => {
  await deleteApp(client);
  await deleteAdminApp(admin);
});

interface Resp {
  captureId: string;
  proposals: Array<{ title: string; dueAt: string | null; needsReview: boolean }>;
  quota: { used: number; limit: number; resetsAt: string };
}

function extract(text: string, captureId = randomUUID()) {
  return httpsCallable<unknown, Resp>(functions, "extractTasks")({
    captureId,
    type: "text",
    origin: "in_app",
    text,
    clientNow: NOW,
    timezone: "Asia/Jakarta",
  });
}

async function reasonOf(p: Promise<unknown>): Promise<string | undefined> {
  try {
    await p;
    return undefined;
  } catch (err) {
    return (err as { details?: { reason?: string } }).details?.reason;
  }
}

describe("extractTasks (emulator)", () => {
  it("teks → usulan, capture tersimpan, kuota terpotong", async () => {
    const captureId = randomUUID();
    const res = await extract("UTS Statistika 15/12, kuis Kalkulus rabu depan", captureId);
    expect(res.data.proposals.map((p) => p.dueAt)).toEqual([
      "2026-12-15T16:59:00.000Z",
      "2026-12-16T16:59:00.000Z",
    ]);
    // Bulan kuota memakai jam SERVER (jam perangkat bisa dimundurkan).
    expect(res.data.quota).toMatchObject({
      used: 1,
      limit: 30,
      resetsAt: startOfNextMonthUtc(new Date(), "Asia/Jakarta").toISOString(),
    });

    const capture = await getFirestore(admin).doc(`users/${uid}/captures/${captureId}`).get();
    expect(capture.get("status")).toBe("done");
    expect(capture.get("model")).toBe("heuristic@prompt-v1");
    expect(capture.get("proposals")).toHaveLength(2);

    // Panggilan ulang identik (retry jaringan) → hasil sama, kuota tetap.
    const again = await extract("UTS Statistika 15/12, kuis Kalkulus rabu depan", captureId);
    expect(again.data.proposals).toEqual(res.data.proposals);
    expect(again.data.quota.used).toBe(1);

    // Re-extract dengan teks diedit ≤ 10 menit → gratis.
    const edited = await extract("UTS Statistika 16/12", captureId);
    expect(edited.data.proposals[0]!.dueAt).toBe("2026-12-16T16:59:00.000Z");
    expect(edited.data.quota.used).toBe(1);

    const quota = await httpsCallable<unknown, { used: number; plan: string }>(functions, "getQuota")({});
    expect(quota.data).toMatchObject({ used: 1, plan: "free" });
  });

  it("validasi: teks pendek, terlalu panjang, tipe media, request rusak", async () => {
    expect(await reasonOf(extract("hi"))).toBe("TEXT_TOO_SHORT");
    expect(await reasonOf(extract("a".repeat(5001)))).toBe("TEXT_TOO_LONG");
    expect(
      await reasonOf(
        httpsCallable(functions, "extractTasks")({
          captureId: randomUUID(),
          type: "photo",
          origin: "in_app",
          clientNow: NOW,
          timezone: "Asia/Jakarta",
        }),
      ),
    ).toBe("BAD_MEDIA");
    expect(await reasonOf(httpsCallable(functions, "extractTasks")({ captureId: "bukan-uuid" }))).toBe("BAD_REQUEST");
  });

  it("foto (S6): gambar di Storage → usulan + mediaExpiresAt; path asing ditolak", async () => {
    const captureId = randomUUID();
    const path = `captures/${uid}/${captureId}.jpg`;
    // JPEG minimal (heuristik tidak membaca gambar; isi tidak penting).
    await getStorage(admin)
      .bucket()
      .file(path)
      .save(Buffer.from([0xff, 0xd8, 0xff, 0xd9]), { contentType: "image/jpeg" });

    const call = (data: Record<string, unknown>) =>
      httpsCallable<unknown, Resp & { sourceText: string }>(functions, "extractTasks")({
        captureId,
        type: "photo",
        origin: "in_app",
        clientNow: NOW,
        timezone: "Asia/Jakarta",
        ...data,
      });

    const res = await call({ storagePath: path, ocrHint: "TUGAS 2 Deadline: 20 Des 2026 pukul 10.00" });
    expect(res.data.sourceText).toContain("TUGAS 2");
    expect(res.data.proposals[0]!.dueAt).toBe("2026-12-20T03:00:00.000Z");
    const capture = await getFirestore(admin).doc(`users/${uid}/captures/${captureId}`).get();
    expect(capture.get("storagePath")).toBe(path);
    expect(capture.get("mediaExpiresAt").toMillis()).toBeGreaterThan(Date.now() + 29 * 86_400_000);

    // Edit hasil OCR lalu ekstrak ulang → mode teks, gratis.
    const again = await call({ text: "TUGAS 2 Deadline: 21 Des 2026 pukul 10.00" });
    expect(again.data.proposals[0]!.dueAt).toBe("2026-12-21T03:00:00.000Z");
    expect(again.data.quota.used).toBe(res.data.quota.used);

    // Path milik pengguna lain / capture lain → ditolak sebelum kuota.
    expect(await reasonOf(call({ storagePath: `captures/orang-lain/${captureId}.jpg` }))).toBe("BAD_MEDIA");
    expect(await reasonOf(call({ storagePath: `captures/${uid}/${randomUUID()}.jpg` }))).toBe("BAD_MEDIA");
    expect(await reasonOf(call({}))).toBe("BAD_MEDIA");
  });

  it("suara (S7): audio di Storage → transkrip; edit transkrip → ekstrak ulang gratis", async () => {
    const captureId = randomUUID();
    const path = `captures/${uid}/${captureId}.aac`;
    const bucket = getStorage(admin).bucket();
    await bucket.file(path).save(Buffer.from([0xff, 0xf1, 0x50, 0x80]), { contentType: "audio/aac" });

    const call = (data: Record<string, unknown>) =>
      httpsCallable<unknown, Resp & { sourceText: string }>(functions, "extractTasks")({
        captureId,
        type: "voice",
        origin: "in_app",
        clientNow: NOW,
        timezone: "Asia/Jakarta",
        ...data,
      });

    // Heuristik tidak bisa mendengar → transkrip kosong, tanpa usulan.
    const res = await call({ storagePath: path });
    expect(res.data.sourceText).toBe("");
    expect(res.data.proposals).toEqual([]);
    const capture = await getFirestore(admin).doc(`users/${uid}/captures/${captureId}`).get();
    expect(capture.get("type")).toBe("voice");
    expect(capture.get("storagePath")).toBe(path);

    const again = await call({ text: "eh jangan lupa asistensi PKM kamis jam dua siang" });
    expect(again.data.proposals[0]!.dueAt).toBe("2026-12-10T07:00:00.000Z");
    expect(again.data.quota.used).toBe(res.data.quota.used);

    // Isi bukan audio, atau ekstensi gambar untuk suara → ditolak.
    const other = randomUUID();
    await bucket.file(`captures/${uid}/${other}.aac`).save(Buffer.from([1, 2]), { contentType: "image/jpeg" });
    const bad = (storagePath: string) =>
      reasonOf(
        httpsCallable(functions, "extractTasks")({
          captureId: other,
          type: "voice",
          origin: "in_app",
          storagePath,
          clientNow: NOW,
          timezone: "Asia/Jakarta",
        }),
      );
    expect(await bad(`captures/${uid}/${other}.aac`)).toBe("BAD_MEDIA");
    expect(await bad(`captures/${uid}/${other}.jpg`)).toBe("BAD_MEDIA");
  });

  it("kuota habis → QUOTA_EXCEEDED, tidak memanggil AI", async () => {
    const month = monthKey(new Date(), "Asia/Jakarta");
    const usageRef = getFirestore(admin).doc(`users/${uid}/usage/${month}`);
    await usageRef.set({ extractions: 30, windowStartMs: 0, windowCount: 0 }, { merge: true });
    const captureId = randomUUID();
    expect(await reasonOf(extract("tugas besok", captureId))).toBe("QUOTA_EXCEEDED");
    expect((await usageRef.get()).get("extractions")).toBe(30);
    expect((await getFirestore(admin).doc(`users/${uid}/captures/${captureId}`).get()).exists).toBe(false);
  });
});
