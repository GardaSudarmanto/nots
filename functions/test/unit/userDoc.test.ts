import { describe, expect, it } from "vitest";

import { buildNewUserDoc } from "../../src/account/userDoc";
import { hashUid } from "../../src/common/log";

const NOW = new Date("2026-12-07T07:05:00Z");

describe("buildNewUserDoc (FR-02)", () => {
  it("membuat pengguna baru dengan paket free & default dok 05", () => {
    const doc = buildNewUserDoc(
      { uid: "u1", displayName: "Naya Putri", email: "naya@contoh.id", photoURL: "https://x/y.png" },
      NOW,
    );
    expect(doc).toEqual({
      displayName: "Naya Putri",
      email: "naya@contoh.id",
      photoUrl: "https://x/y.png",
      timezone: "Asia/Jakarta",
      plan: "free",
      planExpiresAt: null,
      defaultReminderOffsets: [1440, 180],
      university: null,
      consents: { privacyVersion: null, acceptedAt: null, aiImprovement: false },
      createdAt: NOW,
      updatedAt: NOW,
    });
  });

  it("field kosong/spasi menjadi null", () => {
    const doc = buildNewUserDoc({ uid: "u1", displayName: "   ", email: undefined }, NOW);
    expect(doc.displayName).toBeNull();
    expect(doc.email).toBeNull();
    expect(doc.photoUrl).toBeNull();
  });

  it("memotong nilai terlalu panjang", () => {
    const doc = buildNewUserDoc({ uid: "u1", displayName: "a".repeat(500) }, NOW);
    expect(doc.displayName).toHaveLength(120);
  });

  it("array offset tidak berbagi referensi antar pengguna", () => {
    const a = buildNewUserDoc({ uid: "a" }, NOW);
    a.defaultReminderOffsets.push(60);
    expect(buildNewUserDoc({ uid: "b" }, NOW).defaultReminderOffsets).toEqual([1440, 180]);
  });
});

describe("hashUid (NFR-24)", () => {
  it("deterministik, pendek, dan bukan uid mentah", () => {
    expect(hashUid("u1")).toBe(hashUid("u1"));
    expect(hashUid("u1")).not.toBe(hashUid("u2"));
    expect(hashUid("u1")).toHaveLength(12);
    expect(hashUid("u1")).not.toContain("u1");
  });
});
