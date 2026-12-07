import { createHash } from "node:crypto";

/**
 * NFR-24: log tidak boleh memuat identitas/isi konten pengguna mentah.
 * uid di-hash (pendek, cukup untuk mengorelasikan baris log).
 */
export function hashUid(uid: string): string {
  return createHash("sha256").update(uid).digest("hex").slice(0, 12);
}
