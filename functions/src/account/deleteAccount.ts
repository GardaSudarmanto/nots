/**
 * Callable `deleteAccount` — docs/07, US-1.4, FR-40.
 *
 * Urutan: media Storage → data Firestore (rekursif) → akun Auth. Akun Auth
 * dihapus terakhir supaya bila langkah sebelumnya gagal, pengguna masih bisa
 * masuk dan mengulang. Setiap langkah idempoten.
 */
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import * as logger from "firebase-functions/logger";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { z } from "zod";

import { REGION } from "../common/config";
import { hashUid } from "../common/log";

/** App Check wajib di produksi; emulator tidak punya token perangkat asli. */
const ENFORCE_APP_CHECK = process.env.FUNCTIONS_EMULATOR !== "true";

/** Kata konfirmasi yang diketik pengguna (konfirmasi kedua di app). */
export const DELETE_CONFIRM_WORD = "HAPUS";

const requestSchema = z.object({ confirm: z.literal(DELETE_CONFIRM_WORD) });

export const deleteAccount = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK, timeoutSeconds: 300, memory: "256MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Masuk dulu.", { reason: "AUTH" });
    return handleDeleteAccount(uid, request.data);
  },
);

export interface DeleteDeps {
  db?: FirebaseFirestore.Firestore;
  bucket?: ReturnType<ReturnType<typeof getStorage>["bucket"]>;
  auth?: ReturnType<typeof getAuth>;
}

/** Inti handler — diekspor untuk test integrasi. */
export async function handleDeleteAccount(uid: string, data: unknown, deps: DeleteDeps = {}): Promise<{ ok: true }> {
  if (!requestSchema.safeParse(data ?? {}).success) {
    throw new HttpsError("invalid-argument", `Ketik ${DELETE_CONFIRM_WORD} untuk mengonfirmasi.`, {
      reason: "CONFIRM",
    });
  }
  const db = deps.db ?? getFirestore();
  const bucket = deps.bucket ?? getStorage().bucket();
  const auth = deps.auth ?? getAuth();
  const started = Date.now();

  // 1. Media (foto/suara) milik pengguna.
  await bucket.deleteFiles({ prefix: `captures/${uid}/`, force: true });
  // 2. users/{uid} beserta semua subkoleksi (tasks, captures, usage, devices, feedback).
  await db.recursiveDelete(db.doc(`users/${uid}`));
  // 3. Akun Auth.
  try {
    await auth.deleteUser(uid);
  } catch (err) {
    if ((err as { code?: string }).code !== "auth/user-not-found") throw err;
  }

  // Log audit: hanya uid ter-hash + waktu (docs/07, NFR-24).
  logger.info("account_deleted", { uid: hashUid(uid), ms: Date.now() - started });
  return { ok: true };
}
