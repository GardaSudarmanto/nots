/**
 * Kuota ekstraksi AI (FR-15/16, docs/07). Logika keputusan murni dipisah dari
 * transaksi Firestore agar mudah dites.
 *
 * Model "potong di depan, kembalikan bila gagal": kuota dipotong di dalam
 * transaksi SEBELUM memanggil AI (atomik, tidak bisa dilewati dengan
 * permintaan paralel), lalu dikembalikan bila ekstraksi gagal.
 */
import { FREE_MONTHLY_EXTRACTIONS } from "../common/config";

export type Plan = "free" | "pro" | "org";

/** Batas bulanan per paket. Pro/Org = *fair use* (docs/06 §7, diuji saat beta). */
export const PLAN_LIMITS: Record<Plan, number> = {
  free: FREE_MONTHLY_EXTRACTIONS,
  pro: 300,
  org: 300,
};

/** Maks. permintaan per menit per pengguna (`RATE_LIMITED`). */
export const RATE_LIMIT_PER_MINUTE = 10;
/** Re-extract dengan captureId sama dalam jendela ini gratis (FR-16)… */
export const REEXTRACT_WINDOW_MS = 10 * 60 * 1000;
/** …maksimal sekian kali. */
export const MAX_FREE_REEXTRACTS = 3;

export interface UsageState {
  extractions: number;
  /** Awal jendela rate limit (ms epoch). */
  windowStartMs: number;
  windowCount: number;
}

export interface CaptureState {
  createdAtMs: number;
  /** Jumlah ekstraksi yang sudah dijalankan untuk capture ini. */
  extractCount: number;
  status: "pending" | "done" | "failed";
  /** Kunci permintaan: teks, atau `media:<storagePath>` untuk foto/suara. */
  requestKey: string;
}

export type QuotaDecision =
  | { kind: "reject"; reason: "QUOTA_EXCEEDED" | "RATE_LIMITED" }
  /** Permintaan identik untuk capture yang sudah selesai → kembalikan hasil lama. */
  | { kind: "replay" }
  | { kind: "run"; charge: boolean; next: UsageState };

export function decideQuota(args: {
  usage: UsageState | null;
  capture: CaptureState | null;
  limit: number;
  nowMs: number;
  /** Kunci permintaan sekarang (lihat [CaptureState.requestKey]). */
  requestKey: string;
}): QuotaDecision {
  const { capture, limit, nowMs, requestKey } = args;
  const usage = args.usage ?? { extractions: 0, windowStartMs: 0, windowCount: 0 };

  // Panggilan ulang (mis. retry jaringan) dengan isi sama → idempoten.
  if (capture && capture.status === "done" && capture.requestKey === requestKey) {
    return { kind: "replay" };
  }

  const inWindow = nowMs - usage.windowStartMs < 60_000;
  const windowCount = inWindow ? usage.windowCount : 0;
  if (windowCount >= RATE_LIMIT_PER_MINUTE) return { kind: "reject", reason: "RATE_LIMITED" };

  const freeReextract =
    capture !== null &&
    nowMs - capture.createdAtMs <= REEXTRACT_WINDOW_MS &&
    capture.extractCount <= MAX_FREE_REEXTRACTS &&
    // Capture yang gagal tidak pernah memotong kuota → ulang = ekstraksi baru.
    capture.status !== "failed";

  const charge = !freeReextract;
  if (charge && usage.extractions >= limit) return { kind: "reject", reason: "QUOTA_EXCEEDED" };

  return {
    kind: "run",
    charge,
    next: {
      extractions: usage.extractions + (charge ? 1 : 0),
      windowStartMs: inWindow ? usage.windowStartMs : nowMs,
      windowCount: windowCount + 1,
    },
  };
}
