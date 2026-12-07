/**
 * Callable `extractTasks` — docs/07-api.md. Sprint 4: hanya `type: "text"`
 * (suara & foto menyusul di S6/S7).
 */
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { type AiProvider, AiUnavailableError } from "../ai/provider";
import { aiProvider } from "../ai/select";
import { DEFAULT_TIMEZONE, REGION } from "../common/config";
import { hashUid } from "../common/log";
import { type CaptureState, decideQuota, type Plan, PLAN_LIMITS, type UsageState } from "../quota/quota";
import { isValidTimeZone, monthKey, startOfNextMonthUtc } from "./dates";
import { AiBadOutputError, runTextExtraction } from "./pipeline";
import {
  type ExtractRequest,
  extractRequestSchema,
  type ExtractResponse,
  type Proposal,
  TEXT_MAX,
  TEXT_MIN,
} from "./schema";

/** App Check wajib di produksi; emulator tidak punya token perangkat asli. */
const ENFORCE_APP_CHECK = process.env.FUNCTIONS_EMULATOR !== "true";

function fail(code: ConstructorParameters<typeof HttpsError>[0], reason: string, message: string): never {
  throw new HttpsError(code, message, { reason });
}

export const extractTasks = onCall(
  {
    region: REGION,
    enforceAppCheck: ENFORCE_APP_CHECK,
    timeoutSeconds: 60,
    memory: "512MiB",
    maxInstances: 20,
  },
  async (request): Promise<ExtractResponse> => {
    const uid = request.auth?.uid;
    if (!uid) fail("unauthenticated", "AUTH", "Masuk dulu untuk memakai AI.");
    return handleExtract(uid, request.data, { provider: aiProvider(), now: new Date() });
  },
);

/** Inti handler — diekspor untuk test integrasi tanpa lapisan HTTP. */
export async function handleExtract(
  uid: string,
  data: unknown,
  deps: { provider: AiProvider; now: Date },
): Promise<ExtractResponse> {
  const req = validate(data);
  const text = req.text!.trim();
  const timezone = isValidTimeZone(req.timezone) ? req.timezone : DEFAULT_TIMEZONE;
  const db = getFirestore();
  const userRef = db.doc(`users/${uid}`);
  const usageRef = db.doc(`users/${uid}/usage/${monthKey(deps.now, timezone)}`);
  const captureRef = db.doc(`users/${uid}/captures/${req.captureId}`);
  const nowMs = deps.now.getTime();

  // 1. Transaksi: rate limit + potong kuota + tandai capture pending.
  const gate = await db.runTransaction(async (tx) => {
    const [userSnap, usageSnap, captureSnap] = await Promise.all([
      tx.get(userRef),
      tx.get(usageRef),
      tx.get(captureRef),
    ]);
    const plan = (userSnap.get("plan") as Plan | undefined) ?? "free";
    const limit = PLAN_LIMITS[plan] ?? PLAN_LIMITS.free;
    const usage = usageSnap.exists ? readUsage(usageSnap.data()!) : null;
    const capture = captureSnap.exists ? readCapture(captureSnap.data()!) : null;

    const decision = decideQuota({ usage, capture, limit, nowMs, text });
    if (decision.kind === "reject") return { decision, limit, used: usage?.extractions ?? 0 };
    if (decision.kind === "replay") {
      return {
        decision,
        limit,
        used: usage?.extractions ?? 0,
        proposals: captureSnap.get("proposals") as Proposal[],
      };
    }

    tx.set(
      usageRef,
      {
        extractions: decision.next.extractions,
        limit,
        windowStartMs: decision.next.windowStartMs,
        windowCount: decision.next.windowCount,
        updatedAt: Timestamp.fromDate(deps.now),
      },
      { merge: true },
    );
    tx.set(
      captureRef,
      {
        type: req.type,
        origin: req.origin,
        sourceText: text,
        storagePath: null,
        mediaExpiresAt: null,
        status: "pending",
        extractCount: (capture?.extractCount ?? 0) + 1,
        charged: decision.charge,
        createdAt: capture ? captureSnap.get("createdAt") : Timestamp.fromDate(deps.now),
        updatedAt: Timestamp.fromDate(deps.now),
      },
      { merge: true },
    );
    return { decision, limit, used: decision.next.extractions };
  });

  const quota = {
    used: gate.used,
    limit: gate.limit,
    resetsAt: startOfNextMonthUtc(deps.now, timezone).toISOString(),
  };

  if (gate.decision.kind === "reject") {
    logger.info("extract_rejected", { uid: hashUid(uid), reason: gate.decision.reason });
    if (gate.decision.reason === "QUOTA_EXCEEDED") {
      throw new HttpsError("resource-exhausted", "Kuota AI bulan ini habis.", {
        reason: "QUOTA_EXCEEDED",
        quota,
      });
    }
    fail("resource-exhausted", "RATE_LIMITED", "Pelan-pelan dulu ya, coba lagi sebentar.");
  }
  if (gate.decision.kind === "replay") {
    return { captureId: req.captureId, sourceText: text, proposals: gate.proposals ?? [], quota };
  }
  const charged = gate.decision.charge;

  // 2. Panggil AI di luar transaksi (bisa sampai 20 dtk).
  try {
    const result = await runTextExtraction(deps.provider, {
      captureId: req.captureId,
      text,
      clientNow: req.clientNow,
      timezone,
    });
    await captureRef.update({
      status: "done",
      proposals: result.proposals,
      model: `${result.model}@prompt-${result.promptVersion}`,
      tokensIn: result.tokensIn,
      tokensOut: result.tokensOut,
      latencyMs: result.latencyMs,
      updatedAt: FieldValue.serverTimestamp(),
    });
    // NFR-24: log metrik saja, tanpa isi pesan.
    logger.info("extract_done", {
      uid: hashUid(uid),
      model: result.model,
      prompt: result.promptVersion,
      proposals: result.proposals.length,
      needsReview: result.proposals.filter((p) => p.needsReview).length,
      tokensIn: result.tokensIn,
      tokensOut: result.tokensOut,
      latencyMs: result.latencyMs,
      attempts: result.attempts,
      charged,
      chars: text.length,
    });
    return { captureId: req.captureId, sourceText: text, proposals: result.proposals, quota };
  } catch (err) {
    // 3. Gagal → kembalikan kuota.
    await Promise.all([
      captureRef.update({ status: "failed", updatedAt: FieldValue.serverTimestamp() }),
      charged
        ? usageRef.update({ extractions: FieldValue.increment(-1) })
        : Promise.resolve(),
    ]);
    if (err instanceof AiBadOutputError) {
      logger.warn("extract_bad_output", { uid: hashUid(uid), error: err.message });
      fail("internal", "AI_BAD_OUTPUT", "AI belum bisa membaca pesan ini. Coba lagi atau isi manual.");
    }
    if (err instanceof AiUnavailableError) {
      logger.warn("extract_ai_unavailable", { uid: hashUid(uid), error: err.message });
      fail("unavailable", "AI_UNAVAILABLE", "AI lagi sibuk. Coba lagi atau isi manual.");
    }
    throw err;
  }
}

function validate(data: unknown): ExtractRequest {
  const parsed = extractRequestSchema.safeParse(data);
  if (!parsed.success) fail("invalid-argument", "BAD_REQUEST", "Permintaan tidak valid.");
  const req = parsed.data;
  if (req.type !== "text") {
    fail("invalid-argument", "BAD_MEDIA", "Suara & foto belum didukung di versi ini.");
  }
  const text = req.text?.trim() ?? "";
  if (text.length < TEXT_MIN) fail("invalid-argument", "TEXT_TOO_SHORT", "Teksnya terlalu pendek.");
  if (text.length > TEXT_MAX) fail("invalid-argument", "TEXT_TOO_LONG", `Teks maksimal ${TEXT_MAX} karakter.`);
  return req;
}

function readUsage(d: FirebaseFirestore.DocumentData): UsageState {
  return {
    extractions: Number(d.extractions ?? 0),
    windowStartMs: Number(d.windowStartMs ?? 0),
    windowCount: Number(d.windowCount ?? 0),
  };
}

function readCapture(d: FirebaseFirestore.DocumentData): CaptureState {
  return {
    createdAtMs: (d.createdAt as Timestamp | undefined)?.toMillis() ?? 0,
    extractCount: Number(d.extractCount ?? 0),
    status: d.status,
    sourceText: String(d.sourceText ?? ""),
  };
}

/** Callable `getQuota` — docs/07. */
export const getQuota = onCall(
  { region: REGION, enforceAppCheck: ENFORCE_APP_CHECK },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) fail("unauthenticated", "AUTH", "Masuk dulu.");
    return readQuota(uid, new Date());
  },
);

export async function readQuota(uid: string, now: Date) {
  const db = getFirestore();
  const userSnap = await db.doc(`users/${uid}`).get();
  const timezone = (userSnap.get("timezone") as string | undefined) ?? DEFAULT_TIMEZONE;
  const tz = isValidTimeZone(timezone) ? timezone : DEFAULT_TIMEZONE;
  const plan = (userSnap.get("plan") as Plan | undefined) ?? "free";
  const usageSnap = await db.doc(`users/${uid}/usage/${monthKey(now, tz)}`).get();
  return {
    used: Number(usageSnap.get("extractions") ?? 0),
    limit: PLAN_LIMITS[plan] ?? PLAN_LIMITS.free,
    plan,
    resetsAt: startOfNextMonthUtc(now, tz).toISOString(),
  };
}
