import { describe, expect, it } from "vitest";

import {
  type CaptureState,
  decideQuota,
  MAX_FREE_REEXTRACTS,
  RATE_LIMIT_PER_MINUTE,
  REEXTRACT_WINDOW_MS,
  type UsageState,
} from "../../src/quota/quota";

const NOW = 1_800_000_000_000;
const usage = (over: Partial<UsageState> = {}): UsageState => ({
  extractions: 0,
  windowStartMs: 0,
  windowCount: 0,
  ...over,
});
const capture = (over: Partial<CaptureState> = {}): CaptureState => ({
  createdAtMs: NOW - 60_000,
  extractCount: 1,
  status: "done",
  requestKey: "teks lama",
  ...over,
});

describe("decideQuota (FR-15/16)", () => {
  it("pertama kali: potong kuota & mulai jendela rate limit", () => {
    expect(decideQuota({ usage: null, capture: null, limit: 30, nowMs: NOW, requestKey: "a" })).toEqual({
      kind: "run",
      charge: true,
      next: { extractions: 1, windowStartMs: NOW, windowCount: 1 },
    });
  });

  it("ekstraksi ke-31 paket gratis ditolak", () => {
    const d = decideQuota({ usage: usage({ extractions: 30 }), capture: null, limit: 30, nowMs: NOW, requestKey: "a" });
    expect(d).toEqual({ kind: "reject", reason: "QUOTA_EXCEEDED" });
  });

  it(`> ${RATE_LIMIT_PER_MINUTE}/menit ditolak; jendela baru setelah 60 dtk`, () => {
    const busy = usage({ windowStartMs: NOW - 30_000, windowCount: RATE_LIMIT_PER_MINUTE });
    expect(decideQuota({ usage: busy, capture: null, limit: 30, nowMs: NOW, requestKey: "a" })).toEqual({
      kind: "reject",
      reason: "RATE_LIMITED",
    });
    const later = decideQuota({ usage: busy, capture: null, limit: 30, nowMs: NOW + 31_000, requestKey: "a" });
    expect(later).toMatchObject({ kind: "run", next: { windowCount: 1, windowStartMs: NOW + 31_000 } });
  });

  it("teks sama untuk capture selesai → replay (idempoten, tanpa biaya)", () => {
    const d = decideQuota({ usage: usage(), capture: capture(), limit: 30, nowMs: NOW, requestKey: "teks lama" });
    expect(d).toEqual({ kind: "replay" });
  });

  it("re-extract ≤ 10 menit gratis, termasuk saat kuota habis", () => {
    const d = decideQuota({
      usage: usage({ extractions: 30 }),
      capture: capture(),
      limit: 30,
      nowMs: NOW,
      requestKey: "teks diedit",
    });
    expect(d).toMatchObject({ kind: "run", charge: false, next: { extractions: 30 } });
  });

  it(`re-extract ke-${MAX_FREE_REEXTRACTS + 1} atau lewat 10 menit dipotong`, () => {
    const many = decideQuota({
      usage: usage(),
      capture: capture({ extractCount: MAX_FREE_REEXTRACTS + 1 }),
      limit: 30,
      nowMs: NOW,
      requestKey: "lagi",
    });
    expect(many).toMatchObject({ kind: "run", charge: true });
    const old = decideQuota({
      usage: usage(),
      capture: capture({ createdAtMs: NOW - REEXTRACT_WINDOW_MS - 1 }),
      limit: 30,
      nowMs: NOW,
      requestKey: "lagi",
    });
    expect(old).toMatchObject({ kind: "run", charge: true });
  });

  it("capture gagal (kuota sudah dikembalikan) → ulang dipotong lagi", () => {
    const d = decideQuota({
      usage: usage(),
      capture: capture({ status: "failed" }),
      limit: 30,
      nowMs: NOW,
      requestKey: "teks lama",
    });
    expect(d).toMatchObject({ kind: "run", charge: true });
  });
});
