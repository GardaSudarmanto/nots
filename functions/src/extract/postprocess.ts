/**
 * Pasca-pemrosesan deterministik keluaran model — docs/06 §4 langkah 2–7.
 * Fungsi murni: mudah dites & dipakai ulang oleh runner eval.
 */
import { parseDate, parseTime } from "./dateParser";
import { zonedToUtc } from "./dates";
import type { ModelTask, Proposal, ReviewReason } from "./schema";

export const MAX_PROPOSALS = 10;
export const LOW_CONFIDENCE = 0.7;
const TITLE_MAX = 140;
const COURSE_MAX = 80;

export interface PostprocessContext {
  captureId: string;
  now: Date;
  /** `YYYY-MM-DD` lokal pengguna. */
  localDate: string;
  timezone: string;
}

export function postprocess(tasks: ModelTask[], ctx: PostprocessContext): Proposal[] {
  return tasks.slice(0, MAX_PROPOSALS).map((t, i) => toProposal(t, i, ctx));
}

function clip(v: string | null, max: number): string | null {
  const s = v?.trim().replace(/\s+/g, " ");
  return s ? s.slice(0, max) : null;
}

function toProposal(t: ModelTask, index: number, ctx: PostprocessContext): Proposal {
  const reasons = new Set<ReviewReason>();
  const confidence = { ...t.confidence };
  let dueDate = t.dueDate;
  let dueTime = t.dueTime;

  // Langkah 2: periksa ulang tanggal & jam dengan parser rule-based.
  const expression = t.dateExpression ?? t.sourceSpan;
  if (expression) {
    const parsedDate = parseDate(expression, ctx.localDate);
    if (parsedDate.ambiguous) {
      reasons.add("tanggal_ambigu");
      confidence.date = Math.min(confidence.date, 0.5);
    }
    if (parsedDate.date && parsedDate.date !== dueDate) {
      // Parser yakin → hasil parser dipakai; tetap minta pengguna mengecek.
      if (!parsedDate.ambiguous) dueDate = parsedDate.date;
      reasons.add("tanggal_ambigu");
      confidence.date = Math.min(confidence.date, 0.5);
    }
    const parsedTime = parseTime(expression);
    if (parsedTime.time && parsedTime.time !== dueTime) {
      dueTime = parsedTime.time;
      reasons.add("tanggal_ambigu");
      confidence.time = Math.min(confidence.time, 0.5);
    }
  }

  // Langkah 4: jam kosong → sepanjang hari (23.59).
  const allDay = dueTime === null;
  if (dueDate && allDay) reasons.add("jam_tidak_disebut");

  // Langkah 7: konversi ke UTC memakai zona pengguna.
  const dueAt = dueDate ? zonedToUtc(dueDate, dueTime ?? "23:59", ctx.timezone) : null;

  // Langkah 3: tenggat di masa lalu.
  if (dueAt && dueAt.getTime() < ctx.now.getTime()) reasons.add("tanggal_lewat");

  const title = clip(t.title, TITLE_MAX);
  if (!title || !dueAt) reasons.add("field_kosong");

  // Langkah 5: keyakinan rendah.
  if (
    confidence.title < LOW_CONFIDENCE ||
    (dueAt && confidence.date < LOW_CONFIDENCE) ||
    (dueAt && !allDay && confidence.time < LOW_CONFIDENCE)
  ) {
    reasons.add("keyakinan_rendah");
  }

  const reviewReasons = [...reasons];
  return {
    id: `${ctx.captureId}-${index}`,
    title,
    course: clip(t.course, COURSE_MAX),
    dueAt: dueAt?.toISOString() ?? null,
    allDay,
    confidence,
    needsReview: reviewReasons.length > 0,
    reviewReasons,
    sourceSpan: clip(t.sourceSpan, 500),
  };
}
