import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import { deleteObject, getBytes, ref, uploadBytes } from "firebase/storage";
import { afterAll, beforeAll, describe, it } from "vitest";

let env: RulesTestEnvironment;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-nots-rules",
    storage: {
      rules: readFileSync(resolve(__dirname, "../../../storage.rules"), "utf8"),
    },
  });
});

afterAll(async () => {
  await env?.cleanup();
});

const storageAs = (uid: string) => env.authenticatedContext(uid).storage();
const bytes = (n: number) => new Uint8Array(n);

describe("captures/{uid}/{file}", () => {
  it("pemilik bisa mengunggah audio & foto kecil", async () => {
    await assertSucceeds(
      uploadBytes(ref(storageAs("alice"), "captures/alice/c1.m4a"), bytes(1024), {
        contentType: "audio/mp4",
      }),
    );
    await assertSucceeds(
      uploadBytes(ref(storageAs("alice"), "captures/alice/c2.jpg"), bytes(1024), {
        contentType: "image/jpeg",
      }),
    );
  });

  it("tidak bisa mengunggah ke folder orang lain", async () => {
    await assertFails(
      uploadBytes(ref(storageAs("bob"), "captures/alice/x.jpg"), bytes(10), {
        contentType: "image/jpeg",
      }),
    );
  });

  it("menolak tipe selain audio/gambar", async () => {
    await assertFails(
      uploadBytes(ref(storageAs("alice"), "captures/alice/x.pdf"), bytes(10), {
        contentType: "application/pdf",
      }),
    );
  });

  it("menolak file ≥ 3 MB", async () => {
    await assertFails(
      uploadBytes(ref(storageAs("alice"), "captures/alice/big.jpg"), bytes(3 * 1024 * 1024), {
        contentType: "image/jpeg",
      }),
    );
  });

  it("orang lain tidak bisa membaca; pemilik tidak bisa menghapus (backend yang hapus)", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await uploadBytes(ref(ctx.storage(), "captures/alice/seed.jpg"), bytes(10), {
        contentType: "image/jpeg",
      });
    });
    await assertSucceeds(getBytes(ref(storageAs("alice"), "captures/alice/seed.jpg")));
    await assertFails(getBytes(ref(storageAs("bob"), "captures/alice/seed.jpg")));
    await assertFails(deleteObject(ref(storageAs("alice"), "captures/alice/seed.jpg")));
  });

  it("path di luar captures ditolak", async () => {
    await assertFails(
      uploadBytes(ref(storageAs("alice"), "public/x.jpg"), bytes(10), {
        contentType: "image/jpeg",
      }),
    );
  });
});
