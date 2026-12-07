/**
 * Runner evaluasi AI ekstraksi — docs/06 §6.
 *
 *   npm run eval -- --provider gemini --model gemini-2.5-flash-lite
 *   npm run eval -- --provider heuristic            # tanpa AI (batas bawah)
 *   npm run eval -- --provider gemini --baseline ../eval/baseline.json   # gerbang CI
 *
 * Opsi biaya (isi dari halaman harga resmi penyedia — jangan menebak):
 *   --price-in <USD/1 jt token> --price-out <USD/1 jt token> --usd-idr <kurs>
 *
 * Gemini: set GEMINI_API_KEY (Developer API) ATAU GOOGLE_CLOUD_PROJECT +
 * kredensial gcloud (Vertex AI).
 */
/* eslint-disable no-console -- skrip CLI, bukan kode Functions */
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { parseArgs } from "node:util";

import { GeminiProvider } from "../src/ai/gemini";
import { HeuristicProvider } from "../src/ai/heuristic";
import type { AiProvider } from "../src/ai/provider";
import { DEFAULT_MODEL, DEFAULT_VERTEX_LOCATION } from "../src/ai/select";
import { runTextExtraction } from "../src/extract/pipeline";
import { PROMPT_VERSION } from "../src/extract/prompts/v1";
import { computeMetrics, type Metrics, pct, regressions, type Sample, type SampleRun, TARGETS, type TaskRow } from "./score";

const { values: args } = parseArgs({
  options: {
    provider: { type: "string", default: "heuristic" },
    model: { type: "string", default: DEFAULT_MODEL },
    prompt: { type: "string", default: PROMPT_VERSION },
    split: { type: "string", default: "eval" },
    dataset: { type: "string", default: "../eval/dataset" },
    out: { type: "string", default: "../eval/reports" },
    baseline: { type: "string" },
    concurrency: { type: "string", default: "4" },
    "price-in": { type: "string" },
    "price-out": { type: "string" },
    "usd-idr": { type: "string" },
  },
});

function loadSamples(dir: string): Sample[] {
  return readdirSync(dir)
    .filter((f) => f.endsWith(".jsonl"))
    .flatMap((f) =>
      readFileSync(join(dir, f), "utf8")
        .split("\n")
        .filter((l) => l.trim())
        .map((l) => JSON.parse(l) as Sample),
    );
}

function provider(): AiProvider {
  if (args.provider === "heuristic") return new HeuristicProvider();
  if (args.provider === "gemini") {
    return new GeminiProvider({
      model: args.model!,
      apiKey: process.env.GEMINI_API_KEY,
      project: process.env.GOOGLE_CLOUD_PROJECT,
      location: process.env.VERTEX_LOCATION ?? DEFAULT_VERTEX_LOCATION,
    });
  }
  throw new Error(`Penyedia tidak dikenal: ${args.provider}`);
}

async function runAll(p: AiProvider, samples: Sample[], concurrency: number): Promise<SampleRun[]> {
  const results: SampleRun[] = new Array(samples.length);
  let next = 0;
  async function worker() {
    while (next < samples.length) {
      const i = next++;
      const sample = samples[i]!;
      const started = Date.now();
      try {
        const r = await runTextExtraction(p, {
          captureId: sample.id,
          text: sample.input,
          clientNow: sample.clientNow,
          timezone: sample.timezone,
        });
        results[i] = { sample, proposals: r.proposals, latencyMs: r.latencyMs, tokensIn: r.tokensIn, tokensOut: r.tokensOut };
      } catch (err) {
        results[i] = { sample, proposals: [], latencyMs: Date.now() - started, tokensIn: 0, tokensOut: 0, error: (err as Error).message };
      }
      process.stdout.write(".");
    }
  }
  await Promise.all(Array.from({ length: concurrency }, worker));
  process.stdout.write("\n");
  return results;
}

function costPerExtractionIdr(m: Metrics): number | null {
  const pin = Number(args["price-in"]);
  const pout = Number(args["price-out"]);
  const kurs = Number(args["usd-idr"]);
  if (!pin || !pout || !kurs) return null;
  return ((m.avgTokensIn * pin + m.avgTokensOut * pout) / 1_000_000) * kurs;
}

function csv(rows: TaskRow[]): string {
  const head = ["sampleId", "kind", "expectedTitle", "gotTitle", "expectedDue", "gotDue", "dateCorrect", "courseCorrect", "needsReview"];
  const esc = (v: unknown) => {
    const s = v === null || v === undefined ? "" : String(v);
    return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  return [head.join(","), ...rows.map((r) => head.map((h) => esc(r[h as keyof TaskRow])).join(","))].join("\n") + "\n";
}

function markdown(title: string, m: Metrics, runs: SampleRun[], rows: TaskRow[], skipped: number, cost: number | null, regress: string[]): string {
  const mark = (v: number, t: number) => (v >= t ? "✅" : "❌");
  const lines = [
    `# ${title}`,
    "",
    `Sampel: **${m.samples}** (split \`${args.split}\`, teks) · dilewati (foto/suara, belum didukung): ${skipped} · error: ${m.errors}`,
    "",
    "| Metrik | Nilai | Target MVP | |",
    "|---|---|---|---|",
    `| Akurasi tanggal+jam | ${pct(m.dateAccuracy)} | ≥ ${pct(TARGETS.dateAccuracy)} | ${mark(m.dateAccuracy, TARGETS.dateAccuracy)} |`,
    `| Recall tugas | ${pct(m.recall)} (${m.matched}/${m.expectedTasks}) | ≥ ${pct(TARGETS.recall)} | ${mark(m.recall, TARGETS.recall)} |`,
    `| Presisi tugas | ${pct(m.precision)} (${m.matched}/${m.proposedTasks}) | ≥ ${pct(TARGETS.precision)} | ${mark(m.precision, TARGETS.precision)} |`,
    `| Akurasi mata kuliah | ${pct(m.courseAccuracy)} | ≥ ${pct(TARGETS.courseAccuracy)} | ${mark(m.courseAccuracy, TARGETS.courseAccuracy)} |`,
    `| Kalibrasi review | ${pct(m.reviewCalibration)} | ≥ ${pct(TARGETS.reviewCalibration)} | ${mark(m.reviewCalibration, TARGETS.reviewCalibration)} |`,
    `| Latensi p95 | ${(m.latencyP95Ms / 1000).toFixed(2)} dtk | ≤ 6 dtk | ${m.latencyP95Ms <= 6000 ? "✅" : "❌"} |`,
    `| Token rata-rata | in ${m.avgTokensIn.toFixed(0)} / out ${m.avgTokensOut.toFixed(0)} | | |`,
    `| Biaya / ekstraksi | ${cost === null ? "— (isi --price-in/--price-out/--usd-idr)" : `Rp${cost.toFixed(2)}`} | ≤ Rp5 | ${cost === null ? "" : cost <= 5 ? "✅" : "❌"} |`,
    "",
  ];
  if (regress.length) lines.push("## ❌ Regresi terhadap baseline", "", ...regress.map((r) => `- ${r}`), "");
  const bad = rows.filter((r) => r.kind !== "match" || !r.dateCorrect || !r.courseCorrect);
  lines.push("## Kasus salah", "");
  if (bad.length === 0) lines.push("Tidak ada. 🎉");
  else {
    lines.push("| Sampel | Jenis | Label | Hasil | Due label | Due hasil | Review? |", "|---|---|---|---|---|---|---|");
    for (const r of bad) {
      lines.push(`| ${r.sampleId} | ${r.kind === "match" ? (r.dateCorrect ? "matkul salah" : "tanggal salah") : r.kind === "missed" ? "terlewat" : "usulan lebih"} | ${r.expectedTitle ?? ""} | ${r.gotTitle ?? ""} | ${r.expectedDue ?? ""} | ${r.gotDue ?? ""} | ${r.needsReview ? "ya" : "**tidak**"} |`);
    }
  }
  const errs = runs.filter((r) => r.error);
  if (errs.length) lines.push("", "## Error", "", ...errs.map((r) => `- ${r.sample.id}: ${r.error}`));
  return lines.join("\n") + "\n";
}

async function main() {
  const all = loadSamples(resolve(args.dataset!));
  const inSplit = all.filter((s) => args.split === "all" || s.split === args.split);
  const samples = inSplit.filter((s) => s.type === "text");
  const p = provider();
  console.log(`Evaluasi ${samples.length} sampel dengan ${p.id}, prompt ${args.prompt}…`);

  const runs = await runAll(p, samples, Number(args.concurrency));
  const { metrics, rows } = computeMetrics(runs);
  const baseline = args.baseline ? (JSON.parse(readFileSync(resolve(args.baseline), "utf8")) as Partial<Metrics>) : null;
  const regress = baseline ? regressions(metrics, baseline) : [];
  const cost = costPerExtractionIdr(metrics);

  const stamp = new Date().toISOString().slice(0, 16).replace(/[:T]/g, "-");
  const name = `${stamp}_${p.id.replace(/[^a-z0-9.-]+/gi, "_")}_prompt-${args.prompt}`;
  const outDir = resolve(args.out!);
  mkdirSync(outDir, { recursive: true });
  const title = `Laporan eval — ${p.id} · prompt ${args.prompt}`;
  writeFileSync(join(outDir, `${name}.md`), markdown(title, metrics, runs, rows, inSplit.length - samples.length, cost, regress));
  writeFileSync(join(outDir, `${name}.csv`), csv(rows));
  writeFileSync(join(outDir, `${name}.json`), JSON.stringify({ provider: p.id, prompt: args.prompt, metrics, costIdr: cost }, null, 2) + "\n");

  console.log(
    `tanggal ${pct(metrics.dateAccuracy)} · recall ${pct(metrics.recall)} · presisi ${pct(metrics.precision)} · matkul ${pct(metrics.courseAccuracy)} · kalibrasi ${pct(metrics.reviewCalibration)}`,
  );
  console.log(`Laporan: ${join(outDir, name)}.md`);
  if (regress.length) {
    console.error(`Regresi:\n- ${regress.join("\n- ")}`);
    process.exit(1);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
