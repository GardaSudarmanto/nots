/** Konfigurasi bersama backend. Lihat docs/03-SRS.md (NFR-26). */
export const REGION = "asia-southeast2"; // Jakarta

/** Zona waktu bawaan bila perangkat belum melapor (docs/01-PRD.md §7). */
export const DEFAULT_TIMEZONE = "Asia/Jakarta";

/** Offset pengingat bawaan dalam menit: 1 hari + 3 jam (keputusan D-06). */
export const DEFAULT_REMINDER_OFFSETS_MIN = [1440, 180] as const;

/** Kuota ekstraksi AI paket Gratis per bulan (BP Tabel 13). */
export const FREE_MONTHLY_EXTRACTIONS = 30;

/** Versi kebijakan privasi yang berlaku; naikkan saat teks berubah. */
export const PRIVACY_POLICY_VERSION = "2027-01-draft";
