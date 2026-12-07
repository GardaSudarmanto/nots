/**
 * Penilaian hasil ekstraksi terhadap label — metrik docs/06 §6.
 * Fungsi murni; dipakai runner (eval/run.ts) dan dites di test/unit.
 */
import { zonedToUtc } from "../src/extract/dates";
import type { Proposal } from "../src/extract/schema";

export interface ExpectedTask {
  title: string;
  course: string | null;
  dueDate: string | null;
  dueTime: string | null;
}

export interface Sample {
  id: string;
  type: "text" | "photo" | "voice";
  input: string;
  clientNow: string;
  timezone: string;
  expected: ExpectedTask[];
  split: "fewshot" | "eval";
  tags?: string[];
  notes?: string;
}

export interface SampleRun {
  sample: Sample;
  proposals: Proposal[];
  latencyMs: number;
  tokensIn: number;
  tokensOut: number;
  error?: string;
}

export interface TaskRow {
  sampleId: string;
  expectedTitle: string | null;
  gotTitle: string | null;
  expectedDue: string | null;
  gotDue: string | null;
  dateCorrect: boolean;
  courseCorrect: boolean;
  needsReview: boolean;
  /** "match" | "missed" (label tak terdeteksi) | "extra" (usulan tanpa label) */
  kind: "match" | "missed" | "extra";
}

export interface Metrics {
  samples: number;
  errors: number;
  expectedTasks: number;
  proposedTasks: number;
  matched: number;
  /** Akurasi tanggal+jam atas tugas yang cocok. */
  dateAccuracy: number;
  recall: number;
  precision: number;
  courseAccuracy: number;
  /** % kesalahan tanggal yang sudah ditandai needsReview. */
  reviewCalibration: number;
  latencyP95Ms: number;
  avgTokensIn: number;
  avgTokensOut: number;
}

/** Alias mata kuliah umum → bentuk kanonik (lowercase). */
const COURSE_ALIASES: Record<string, string> = {
  basdat: "basis data",
  bd: "basis data",
  pbo: "pemrograman berorientasi objek",
  rpl: "rekayasa perangkat lunak",
  statis: "statistika",
  kalkulus: "kalkulus",
};

function normCourse(c: string | null): string | null {
  if (!c) return null;
  const s = c.toLowerCase().trim().replace(/\s+/g, " ");
  return COURSE_ALIASES[s] ?? s;
}

function words(s: string | null): Set<string> {
  return new Set(
    (s ?? "")
      .toLowerCase()
      .replace(/[^\p{L}\p{N}\s]/gu, " ")
      .split(/\s+/)
      .filter((w) => w.length > 0),
  );
}

export function titleSimilarity(a: string | null, b: string | null): number {
  const x = words(a);
  const y = words(b);
  if (x.size === 0 || y.size === 0) return 0;
  let inter = 0;
  for (const w of x) if (y.has(w)) inter++;
  return inter / (x.size + y.size - inter);
}

export function expectedDueAt(t: ExpectedTask, timezone: string): string | null {
  if (!t.dueDate) return null;
  return zonedToUtc(t.dueDate, t.dueTime ?? "23:59", timezone).toISOString();
}

function dateCorrect(t: ExpectedTask, p: Proposal, timezone: string): boolean {
  const want = expectedDueAt(t, timezone);
  if (want === null) return p.dueAt === null;
  // Jam null pada label benar bila usulan juga "sepanjang hari".
  return p.dueAt === want && p.allDay === (t.dueTime === null);
}

function courseCorrect(t: ExpectedTask, p: Proposal): boolean {
  return normCourse(t.course) === normCourse(p.course);
}

/** Pasangkan label ↔ usulan secara greedy berdasarkan kemiripan. */
export function matchSample(run: SampleRun): TaskRow[] {
  const { sample, proposals } = run;
  const tz = sample.timezone;
  const pairs: Array<{ e: number; p: number; score: number }> = [];
  sample.expected.forEach((t, e) => {
    proposals.forEach((p, i) => {
      const sim = titleSimilarity(t.title, p.title);
      const sameDue = p.dueAt !== null && p.dueAt === expectedDueAt(t, tz) ? 1 : 0;
      if (sim < 0.2 && sameDue === 0) return;
      pairs.push({ e, p: i, score: sim + sameDue + (courseCorrect(t, p) ? 0.25 : 0) });
    });
  });
  pairs.sort((a, b) => b.score - a.score);

  const usedE = new Set<number>();
  const usedP = new Set<number>();
  const rows: TaskRow[] = [];
  for (const { e, p } of pairs) {
    if (usedE.has(e) || usedP.has(p)) continue;
    usedE.add(e);
    usedP.add(p);
    const t = sample.expected[e]!;
    const prop = proposals[p]!;
    rows.push({
      sampleId: sample.id,
      expectedTitle: t.title,
      gotTitle: prop.title,
      expectedDue: expectedDueAt(t, tz),
      gotDue: prop.dueAt,
      dateCorrect: dateCorrect(t, prop, tz),
      courseCorrect: courseCorrect(t, prop),
      needsReview: prop.needsReview,
      kind: "match",
    });
  }
  sample.expected.forEach((t, e) => {
    if (usedE.has(e)) return;
    rows.push({
      sampleId: sample.id,
      expectedTitle: t.title,
      gotTitle: null,
      expectedDue: expectedDueAt(t, tz),
      gotDue: null,
      dateCorrect: false,
      courseCorrect: false,
      needsReview: false,
      kind: "missed",
    });
  });
  proposals.forEach((prop, i) => {
    if (usedP.has(i)) return;
    rows.push({
      sampleId: sample.id,
      expectedTitle: null,
      gotTitle: prop.title,
      expectedDue: null,
      gotDue: prop.dueAt,
      dateCorrect: false,
      courseCorrect: false,
      needsReview: prop.needsReview,
      kind: "extra",
    });
  });
  return rows;
}

function ratio(n: number, d: number): number {
  return d === 0 ? 1 : n / d;
}

function percentile(values: number[], p: number): number {
  if (values.length === 0) return 0;
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.min(sorted.length - 1, Math.ceil((p / 100) * sorted.length) - 1)]!;
}

export function computeMetrics(runs: SampleRun[]): { metrics: Metrics; rows: TaskRow[] } {
  const rows = runs.flatMap(matchSample);
  const matched = rows.filter((r) => r.kind === "match");
  const wrongDates = matched.filter((r) => !r.dateCorrect);
  const expectedTasks = runs.reduce((n, r) => n + r.sample.expected.length, 0);
  const proposedTasks = runs.reduce((n, r) => n + r.proposals.length, 0);
  const ok = runs.filter((r) => !r.error);
  return {
    rows,
    metrics: {
      samples: runs.length,
      errors: runs.length - ok.length,
      expectedTasks,
      proposedTasks,
      matched: matched.length,
      dateAccuracy: ratio(matched.filter((r) => r.dateCorrect).length, matched.length),
      recall: ratio(matched.length, expectedTasks),
      precision: ratio(matched.length, proposedTasks),
      courseAccuracy: ratio(matched.filter((r) => r.courseCorrect).length, matched.length),
      reviewCalibration: ratio(wrongDates.filter((r) => r.needsReview).length, wrongDates.length),
      latencyP95Ms: percentile(
        ok.map((r) => r.latencyMs),
        95,
      ),
      avgTokensIn: ratio(
        ok.reduce((n, r) => n + r.tokensIn, 0),
        ok.length,
      ),
      avgTokensOut: ratio(
        ok.reduce((n, r) => n + r.tokensOut, 0),
        ok.length,
      ),
    },
  };
}

/** Target MVP (docs/06 §6). */
export const TARGETS = {
  dateAccuracy: 0.9,
  recall: 0.9,
  precision: 0.85,
  courseAccuracy: 0.8,
  reviewCalibration: 0.8,
} as const;

export type GatedMetric = keyof typeof TARGETS;

/** Gerbang rilis: metrik tidak boleh turun dibanding baseline produksi. */
export function regressions(current: Metrics, baseline: Partial<Metrics>): string[] {
  const out: string[] = [];
  for (const key of Object.keys(TARGETS) as GatedMetric[]) {
    const base = baseline[key];
    if (typeof base === "number" && current[key] + 1e-9 < base) {
      out.push(`${key}: ${pct(current[key])} < baseline ${pct(base)}`);
    }
  }
  return out;
}

export function pct(v: number): string {
  return `${(v * 100).toFixed(1)}%`;
}
