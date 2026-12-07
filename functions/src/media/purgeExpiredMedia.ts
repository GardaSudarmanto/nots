/**
 * `purgeExpiredMedia` — docs/07 §Triggers. Harian 03.00 WIB: hapus file
 * foto/suara di `captures/` yang lebih tua dari masa simpan (D-07 opsi a,
 * FR-41). Teks hasil OCR/transkrip di dokumen capture tetap disimpan.
 *
 * Disapu berdasarkan umur file di Storage (bukan query `mediaExpiresAt`) agar
 * unggahan yatim — diunggah lalu ditinggal sebelum ekstraksi — ikut terhapus.
 */
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import * as logger from "firebase-functions/logger";
import { onSchedule } from "firebase-functions/v2/scheduler";

import { DEFAULT_TIMEZONE, REGION } from "../common/config";
import { MEDIA_RETENTION_DAYS } from "../extract/extractTasks";

const CAPTURE_FILE = /^captures\/([^/]+)\/([^/.]+)\.[a-z0-9]+$/;
const PAGE_SIZE = 500;

export const purgeExpiredMedia = onSchedule(
  {
    schedule: "0 3 * * *",
    timeZone: DEFAULT_TIMEZONE,
    region: REGION,
    timeoutSeconds: 540,
    memory: "256MiB",
    retryCount: 1,
  },
  async () => {
    const result = await purgeMedia({ now: new Date() });
    logger.info("purge_media_done", result);
  },
);

export interface PurgeResult {
  scanned: number;
  deleted: number;
  /** Dokumen capture yang ditandai media-nya sudah dihapus. */
  capturesUpdated: number;
  errors: number;
}

/** Inti penyapuan — diekspor untuk test integrasi (emulator Storage). */
export async function purgeMedia(opts: {
  now: Date;
  retentionDays?: number;
  bucket?: ReturnType<ReturnType<typeof getStorage>["bucket"]>;
  db?: FirebaseFirestore.Firestore;
}): Promise<PurgeResult> {
  const cutoffMs = opts.now.getTime() - (opts.retentionDays ?? MEDIA_RETENTION_DAYS) * 86_400_000;
  const bucket = opts.bucket ?? getStorage().bucket();
  const db = opts.db ?? getFirestore();
  const res: PurgeResult = {
    scanned: 0,
    deleted: 0,
    capturesUpdated: 0,
    errors: 0,
  };

  let pageToken: string | undefined;
  do {
    const [files, next] = await bucket.getFiles({
      prefix: "captures/",
      maxResults: PAGE_SIZE,
      pageToken,
      autoPaginate: false,
    });
    pageToken = (next as { pageToken?: string } | undefined)?.pageToken;

    await Promise.all(
      files.map(async (file) => {
        res.scanned++;
        const created = Date.parse(String(file.metadata.timeCreated ?? ""));
        if (!Number.isFinite(created) || created >= cutoffMs) return;
        try {
          await file.delete({ ignoreNotFound: true });
          res.deleted++;
        } catch (err) {
          res.errors++;
          logger.warn("purge_media_delete_failed", {
            error: (err as Error).message,
          });
          return;
        }
        const m = CAPTURE_FILE.exec(file.name);
        if (!m) return;
        const ref = db.doc(`users/${m[1]}/captures/${m[2]}`);
        try {
          await ref.update({
            storagePath: null,
            mediaDeletedAt: Timestamp.fromDate(opts.now),
            updatedAt: FieldValue.serverTimestamp(),
          });
          res.capturesUpdated++;
        } catch {
          // Unggahan yatim: belum pernah ada dokumen capture-nya.
        }
      }),
    );
  } while (pageToken);

  return res;
}
