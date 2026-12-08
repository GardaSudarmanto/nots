/**
 * Callable `exportData` — docs/07, FR-44 (hak akses data, UU PDP).
 *
 * Penyimpangan dari draf docs/07 (signed URL 1 jam): JSON dikembalikan
 * langsung di respons. Data satu mahasiswa kecil (tugas + teks tangkapan),
 * jadi tidak perlu file perantara di Storage yang harus dibersihkan lagi, dan
 * tidak butuh izin `signBlob` akun layanan. App menyimpannya ke file lalu
 * membuka lembar bagikan.
 */
import { DocumentReference, getFirestore, GeoPoint, Timestamp } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { REGION } from "../common/config";
import { hashUid } from "../common/log";

const ENFORCE_APP_CHECK = process.env.FUNCTIONS_EMULATOR !== "true";

/** Batas aman di bawah batas respons callable (10 MB). */
export const EXPORT_MAX_BYTES = 8 * 1024 * 1024;
export const EXPORT_FORMAT_VERSION = 1;

/** Subkoleksi `users/{uid}` yang diekspor, beserta field yang tidak ikut. */
const COLLECTIONS: Record<string, readonly string[]> = {
  tasks: ["searchText"],
  captures: [],
  usage: ["windowStartMs", "windowCount"],
  // Token FCM adalah kredensial teknis perangkat, bukan data pribadi yang berguna.
  devices: ["fcmToken"],
  feedback: [],
};

export interface ExportResponse {
  fileName: string;
  exportedAt: string;
  /** JSON (string) agar bentuknya utuh saat lewat callable. */
  json: string;
}

export const exportData = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK, timeoutSeconds: 120, memory: "512MiB" },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Masuk dulu.", { reason: "AUTH" });
    return handleExportData(uid, { now: new Date() });
  },
);

export async function handleExportData(
  uid: string,
  deps: { now: Date; db?: FirebaseFirestore.Firestore },
): Promise<ExportResponse> {
  const db = deps.db ?? getFirestore();
  const userRef = db.doc(`users/${uid}`);
  const userSnap = await userRef.get();

  const out: Record<string, unknown> = {
    format: "nots-export",
    version: EXPORT_FORMAT_VERSION,
    exportedAt: deps.now.toISOString(),
    profile: userSnap.exists ? toPlain(userSnap.data()) : null,
  };
  for (const [name, omit] of Object.entries(COLLECTIONS)) {
    const snap = await userRef.collection(name).get();
    out[name] = snap.docs.map((d) => ({ id: d.id, ...(toPlain(without(d.data(), omit)) as object) }));
  }

  const json = JSON.stringify(out, null, 2);
  if (Buffer.byteLength(json, "utf8") > EXPORT_MAX_BYTES) {
    logger.warn("export_too_large", { uid: hashUid(uid) });
    throw new HttpsError("resource-exhausted", "Data terlalu besar untuk diekspor sekaligus. Hubungi kami.", {
      reason: "TOO_LARGE",
    });
  }
  logger.info("data_exported", { uid: hashUid(uid), bytes: json.length });
  const day = deps.now.toISOString().slice(0, 10);
  return { fileName: `nots-data-${day}.json`, exportedAt: deps.now.toISOString(), json };
}

function without(data: FirebaseFirestore.DocumentData, omit: readonly string[]) {
  const copy = { ...data };
  for (const k of omit) delete copy[k];
  return copy;
}

/** Nilai Firestore → JSON biasa (Timestamp → ISO 8601). */
export function toPlain(value: unknown): unknown {
  if (value === null || value === undefined) return null;
  if (value instanceof Timestamp) return value.toDate().toISOString();
  if (value instanceof Date) return value.toISOString();
  if (value instanceof GeoPoint) return { latitude: value.latitude, longitude: value.longitude };
  if (value instanceof DocumentReference) return value.path;
  if (Array.isArray(value)) return value.map(toPlain);
  if (Buffer.isBuffer(value)) return value.toString("base64");
  if (typeof value === "object") {
    return Object.fromEntries(Object.entries(value as object).map(([k, v]) => [k, toPlain(v)]));
  }
  return value;
}
