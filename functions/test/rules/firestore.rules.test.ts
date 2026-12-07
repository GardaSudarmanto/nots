import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  Timestamp,
  updateDoc,
} from "firebase/firestore";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";

/**
 * Test Security Rules (NFR-21, TC-13). Butuh Firestore emulator:
 *   npm run test:emulator   (dari folder functions/)
 */
let env: RulesTestEnvironment;

const ALICE = "alice";
const BOB = "bob";
const now = Timestamp.fromDate(new Date("2026-12-07T07:00:00Z"));
const due = Timestamp.fromDate(new Date("2026-12-11T16:59:00Z"));

const baseUser = {
  displayName: "Alice",
  email: "alice@contoh.id",
  photoUrl: null,
  timezone: "Asia/Jakarta",
  plan: "free",
  planExpiresAt: null,
  defaultReminderOffsets: [1440, 180],
  university: null,
  consents: { privacyVersion: null, acceptedAt: null, aiImprovement: false },
  createdAt: now,
  updatedAt: now,
};

const validTask = {
  title: "Tugas modul 4",
  course: "PBO",
  dueAt: due,
  allDay: false,
  reminders: [{ offsetMin: 1440, fireAt: due }],
  status: "active",
  source: "manual",
  aiAssisted: false,
  searchText: "tugas modul 4 pbo",
  createdAt: now,
  updatedAt: now,
};

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-nots-rules",
    firestore: {
      rules: readFileSync(resolve(__dirname, "../../../firestore.rules"), "utf8"),
    },
  });
});

afterAll(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  // Seed seperti yang dilakukan onUserCreate (Admin SDK melewati rules).
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `users/${ALICE}`), baseUser);
    await setDoc(doc(db, `users/${BOB}`), { ...baseUser, displayName: "Bob" });
    await setDoc(doc(db, `users/${BOB}/tasks/t1`), validTask);
    await setDoc(doc(db, `users/${ALICE}/tasks/t1`), validTask);
    await setDoc(doc(db, `users/${ALICE}/usage/2026-12`), { extractions: 3, limit: 30 });
  });
});

const as = (uid: string) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe("users/{uid}", () => {
  it("pemilik bisa membaca profilnya", async () => {
    await assertSucceeds(getDoc(doc(as(ALICE), `users/${ALICE}`)));
  });

  it("pengguna lain & anonim tidak bisa membaca (TC-13)", async () => {
    await assertFails(getDoc(doc(as(BOB), `users/${ALICE}`)));
    await assertFails(getDoc(doc(anon(), `users/${ALICE}`)));
  });

  it("pemilik bisa mengubah field profil yang diizinkan", async () => {
    await assertSucceeds(
      updateDoc(doc(as(ALICE), `users/${ALICE}`), {
        timezone: "Asia/Makassar",
        defaultReminderOffsets: [60],
        updatedAt: now,
      }),
    );
  });

  it("klien TIDAK bisa menaikkan paket sendiri (FR-43)", async () => {
    await assertFails(updateDoc(doc(as(ALICE), `users/${ALICE}`), { plan: "pro" }));
    await assertFails(
      updateDoc(doc(as(ALICE), `users/${ALICE}`), { planExpiresAt: now }),
    );
  });

  it("klien tidak bisa mengubah email/createdAt atau menambah field liar", async () => {
    await assertFails(updateDoc(doc(as(ALICE), `users/${ALICE}`), { email: "x@y.z" }));
    await assertFails(updateDoc(doc(as(ALICE), `users/${ALICE}`), { isAdmin: true }));
  });

  it("validasi tipe field profil", async () => {
    await assertFails(
      updateDoc(doc(as(ALICE), `users/${ALICE}`), { defaultReminderOffsets: [] }),
    );
    await assertFails(
      updateDoc(doc(as(ALICE), `users/${ALICE}`), {
        consents: { privacyVersion: "v1", acceptedAt: now, aiImprovement: "ya" },
      }),
    );
  });

  it("klien tidak bisa membuat atau menghapus dokumen user", async () => {
    await assertFails(setDoc(doc(as("carol"), "users/carol"), baseUser));
    await assertFails(deleteDoc(doc(as(ALICE), `users/${ALICE}`)));
  });
});

describe("users/{uid}/tasks", () => {
  it("pemilik bisa membuat tugas valid", async () => {
    await assertSucceeds(setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t2`), validTask));
  });

  it("tidak bisa membaca/menulis/menghapus tugas orang lain (TC-13)", async () => {
    await assertFails(getDoc(doc(as(ALICE), `users/${BOB}/tasks/t1`)));
    await assertFails(setDoc(doc(as(ALICE), `users/${BOB}/tasks/t9`), validTask));
    await assertFails(deleteDoc(doc(as(ALICE), `users/${BOB}/tasks/t1`)));
  });

  it("menolak judul kosong atau > 140 karakter", async () => {
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t3`), { ...validTask, title: "" }),
    );
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t3`), { ...validTask, title: "a".repeat(141) }),
    );
  });

  it("menolak dueAt bukan timestamp, status/source tak dikenal", async () => {
    const ref = doc(as(ALICE), `users/${ALICE}/tasks/t3`);
    await assertFails(setDoc(ref, { ...validTask, dueAt: "besok" }));
    await assertFails(setDoc(ref, { ...validTask, status: "archived" }));
    await assertFails(setDoc(ref, { ...validTask, source: "email" }));
  });

  it("menolak > 5 pengingat (FR-21)", async () => {
    const r = { offsetMin: 60, fireAt: due };
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t3`), {
        ...validTask,
        reminders: [r, r, r, r, r, r],
      }),
    );
  });

  it("menolak field di luar skema", async () => {
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t3`), { ...validTask, plan: "pro" }),
    );
  });

  it("menolak field wajib yang hilang", async () => {
    const { allDay: _omit, ...missing } = validTask;
    await assertFails(setDoc(doc(as(ALICE), `users/${ALICE}/tasks/t3`), missing));
  });

  it("update boleh (tandai selesai) tapi createdAt tidak boleh diubah", async () => {
    const ref = doc(as(ALICE), `users/${ALICE}/tasks/t1`);
    await assertSucceeds(updateDoc(ref, { status: "done", completedAt: now, updatedAt: now }));
    await assertFails(
      updateDoc(ref, { createdAt: Timestamp.fromDate(new Date("2020-01-01")) }),
    );
  });

  it("pemilik bisa menghapus tugasnya", async () => {
    await assertSucceeds(deleteDoc(doc(as(ALICE), `users/${ALICE}/tasks/t1`)));
  });
});

describe("koleksi khusus backend", () => {
  it("kuota bisa dibaca pemilik tapi tidak bisa ditulis (FR-42)", async () => {
    await assertSucceeds(getDoc(doc(as(ALICE), `users/${ALICE}/usage/2026-12`)));
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/usage/2026-12`), { extractions: 0, limit: 999 }),
    );
    await assertFails(getDoc(doc(as(BOB), `users/${ALICE}/usage/2026-12`)));
  });

  it("captures tidak bisa ditulis klien", async () => {
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/captures/c1`), { type: "text", proposals: [] }),
    );
  });

  it("feedback: create-only", async () => {
    const ref = doc(as(ALICE), `users/${ALICE}/feedback/f1`);
    await assertSucceeds(setDoc(ref, { kind: "survey", payload: { score: 4 }, createdAt: now }));
    await assertFails(getDoc(ref));
    await assertFails(setDoc(doc(as(ALICE), `users/${ALICE}/feedback/f2`), { kind: "spam" }));
  });

  it("devices: hanya platform valid", async () => {
    const ok = { fcmToken: "tok", platform: "android", appVersion: "0.1.0", lastSeenAt: now };
    await assertSucceeds(setDoc(doc(as(ALICE), `users/${ALICE}/devices/d1`), ok));
    await assertFails(
      setDoc(doc(as(ALICE), `users/${ALICE}/devices/d2`), { ...ok, platform: "web" }),
    );
  });

  it("koleksi lain di root ditolak", async () => {
    await assertFails(setDoc(doc(as(ALICE), "orgs/o1"), { name: "HMSI" }));
    await assertFails(getDoc(doc(as(ALICE), "subscriptions/s1")));
  });
});

/**
 * Kontrak app ↔ rules: bentuk dokumen persis seperti yang ditulis
 * FirestoreTaskRepository (app/lib/data/tasks/firestore_task_repository.dart).
 * Bila salah satu sisi berubah, test ini harus ikut diperbarui.
 */
describe("kontrak dengan FirestoreTaskRepository (Sprint 2)", () => {
  const appCreate = {
    title: "Tugas modul 4",
    course: null,
    notes: null,
    dueAt: due,
    allDay: true,
    reminders: [
      { offsetMin: 1440, fireAt: Timestamp.fromDate(new Date("2026-12-10T16:59:00Z")) },
      { offsetMin: 180, fireAt: Timestamp.fromDate(new Date("2026-12-11T13:59:00Z")) },
    ],
    searchText: "tugas modul 4",
    sourceSnippet: null,
    status: "active",
    source: "manual",
    captureId: null,
    aiAssisted: false,
    completedAt: null,
    createdAt: now,
    updatedAt: now,
  };
  const later = Timestamp.fromDate(new Date("2026-12-07T08:00:00Z"));
  const taskRef = () => doc(as(ALICE), `users/${ALICE}/tasks/app1`);

  it("create (buat manual) diterima", async () => {
    await assertSucceeds(setDoc(taskRef(), appCreate));
  });

  it("update (edit), setDone, setDone(false), delete, restore diterima", async () => {
    await assertSucceeds(setDoc(taskRef(), appCreate));
    const { status: _s, source: _src, captureId: _c, aiAssisted: _a, completedAt: _ca, createdAt: _cr, ...editable } = appCreate;
    await assertSucceeds(updateDoc(taskRef(), { ...editable, title: "Kuis", course: "PBO", updatedAt: later }));
    await assertSucceeds(updateDoc(taskRef(), { status: "done", completedAt: later, updatedAt: later }));
    await assertSucceeds(updateDoc(taskRef(), { status: "active", completedAt: null, updatedAt: later }));
    await assertSucceeds(updateDoc(taskRef(), { status: "deleted", updatedAt: later }));
    await assertSucceeds(updateDoc(taskRef(), { status: "active", completedAt: null, updatedAt: later }));
  });

  it("tugas dari usulan AI yang disetujui (Sprint 5) diterima", async () => {
    await assertSucceeds(
      setDoc(taskRef(), {
        ...appCreate,
        source: "text",
        captureId: "3f1c2b9e-8a4d-4e7b-9c1d-2a3b4c5d6e7f",
        aiAssisted: true,
        sourceSnippet: "tugas PBO modul 4 dikumpul jumat jam 23.59",
      }),
    );
  });

  it("sourceSnippet (Sprint 7) maks 500 karakter", async () => {
    await assertSucceeds(setDoc(taskRef(), { ...appCreate, sourceSnippet: "a".repeat(500) }));
    await assertFails(setDoc(taskRef(), { ...appCreate, sourceSnippet: "a".repeat(501) }));
    await assertFails(setDoc(taskRef(), { ...appCreate, sourceSnippet: 7 }));
  });

  it("snooze dari notifikasi (Sprint 3) diterima", async () => {
    await assertSucceeds(setDoc(taskRef(), appCreate));
    const [first, second] = appCreate.reminders;
    const until = Timestamp.fromDate(new Date("2026-12-07T09:00:00Z"));
    await assertSucceeds(
      updateDoc(taskRef(), {
        reminders: [{ ...first, snoozedUntil: until }, second],
        updatedAt: later,
      }),
    );
  });

  it("menolak tipe salah pada field opsional", async () => {
    await assertFails(setDoc(taskRef(), { ...appCreate, aiAssisted: "tidak" }));
    await assertFails(setDoc(taskRef(), { ...appCreate, completedAt: "kemarin" }));
    await assertFails(setDoc(taskRef(), { ...appCreate, captureId: 42 }));
    await assertFails(setDoc(taskRef(), { ...appCreate, updatedAt: "sekarang" }));
  });
});
