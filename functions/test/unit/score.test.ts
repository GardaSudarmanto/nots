import { describe, expect, it } from "vitest";

import { computeMetrics, matchSample, regressions, type Sample, type SampleRun, titleSimilarity } from "../../eval/score";
import type { Proposal } from "../../src/extract/schema";

const sample = (over: Partial<Sample> = {}): Sample => ({
  id: "s1",
  type: "text",
  input: "x",
  clientNow: "2026-12-07T14:05:00+07:00",
  timezone: "Asia/Jakarta",
  expected: [
    { title: "UTS", course: "Statistika", dueDate: "2026-12-15", dueTime: null },
    { title: "Kuis", course: "Kalkulus", dueDate: "2026-12-16", dueTime: "07:00" },
  ],
  split: "eval",
  ...over,
});

const prop = (over: Partial<Proposal> = {}): Proposal => ({
  id: "p",
  title: "UTS Statistika",
  course: "Statistika",
  dueAt: "2026-12-15T16:59:00.000Z",
  allDay: true,
  confidence: { title: 1, course: 1, date: 1, time: 1 },
  needsReview: false,
  reviewReasons: [],
  sourceSpan: null,
  ...over,
});

const run = (proposals: Proposal[], s = sample()): SampleRun => ({
  sample: s,
  proposals,
  latencyMs: 100,
  tokensIn: 300,
  tokensOut: 80,
});

describe("score", () => {
  it("kemiripan judul berbasis kata", () => {
    expect(titleSimilarity("UTS", "UTS Statistika")).toBe(0.5);
    expect(titleSimilarity("Kuis", "Laporan")).toBe(0);
    expect(titleSimilarity(null, "x")).toBe(0);
  });

  it("mencocokkan label ↔ usulan tanpa terpengaruh urutan", () => {
    const rows = matchSample(
      run([
        prop({ title: "Kuis Kalkulus", course: "Kalkulus", dueAt: "2026-12-16T00:00:00.000Z", allDay: false }),
        prop(),
      ]),
    );
    expect(rows.map((r) => [r.expectedTitle, r.gotTitle, r.dateCorrect])).toEqual([
      ["UTS", "UTS Statistika", true],
      ["Kuis", "Kuis Kalkulus", true],
    ]);
  });

  it("jam null di label harus allDay di usulan", () => {
    const [row] = matchSample(run([prop({ allDay: false })], sample({ expected: [sample().expected[0]!] })));
    expect(row!.dateCorrect).toBe(false);
  });

  it("metrik: recall, presisi, kalibrasi review", () => {
    const { metrics } = computeMetrics([
      run([
        // tanggal salah tapi ditandai review
        prop({ dueAt: "2026-12-14T16:59:00.000Z", needsReview: true }),
        prop({ title: "Bayar kas", course: null, dueAt: null }), // usulan lebih
      ]),
      run([], sample({ id: "s2", expected: [] })),
    ]);
    expect(metrics.expectedTasks).toBe(2);
    expect(metrics.matched).toBe(1);
    expect(metrics.recall).toBe(0.5);
    expect(metrics.precision).toBe(0.5);
    expect(metrics.dateAccuracy).toBe(0);
    expect(metrics.reviewCalibration).toBe(1);
    expect(metrics.avgTokensIn).toBe(300);
  });

  it("alias mata kuliah dihitung benar", () => {
    const s = sample({ expected: [{ title: "Kuis", course: "Basis Data", dueDate: null, dueTime: null }] });
    const [row] = matchSample(run([prop({ title: "Kuis", course: "basdat", dueAt: null })], s));
    expect(row!.courseCorrect).toBe(true);
  });

  it("gerbang regresi", () => {
    const { metrics } = computeMetrics([run([prop()], sample({ expected: [sample().expected[0]!] }))]);
    expect(regressions(metrics, { dateAccuracy: 0.9, recall: 1 })).toEqual([]);
    expect(regressions({ ...metrics, recall: 0.8 }, { recall: 0.9 })).toEqual(["recall: 80.0% < baseline 90.0%"]);
  });
});
