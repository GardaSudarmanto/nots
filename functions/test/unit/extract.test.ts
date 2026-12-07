import { readFileSync } from "node:fs";
import { join } from "node:path";

import { describe, expect, it } from "vitest";

import { HeuristicProvider } from "../../src/ai/heuristic";
import { AiUnavailableError, ScriptedProvider } from "../../src/ai/provider";
import {
  AiBadOutputError,
  runPhotoExtraction,
  runTextExtraction,
  runVoiceExtraction,
} from "../../src/extract/pipeline";
import { MAX_PROPOSALS, postprocess } from "../../src/extract/postprocess";
import { FEWSHOT_INPUTS_V1, SYSTEM_PROMPT_V1 } from "../../src/extract/prompts/v1";
import type { ModelTask } from "../../src/extract/schema";

const NOW = "2026-12-07T14:05:00+07:00";
const ctx = {
  captureId: "c1",
  now: new Date(NOW),
  localDate: "2026-12-07",
  timezone: "Asia/Jakarta",
};

function task(over: Partial<ModelTask> = {}): ModelTask {
  return {
    title: "Tugas modul 4",
    course: "PBO",
    dueDate: "2026-12-11",
    dueTime: "23:59",
    dateExpression: "jumat jam 23.59",
    confidence: { title: 0.95, course: 0.9, date: 0.9, time: 0.9 },
    sourceSpan: "tugas PBO modul 4 dikumpul jumat jam 23.59",
    ...over,
  };
}

describe("postprocess (docs/06 §4)", () => {
  it("kasus normal: dueAt UTC, tanpa review", () => {
    const [p] = postprocess([task()], ctx);
    expect(p).toMatchObject({
      id: "c1-0",
      title: "Tugas modul 4",
      course: "PBO",
      dueAt: "2026-12-11T16:59:00.000Z",
      allDay: false,
      needsReview: false,
      reviewReasons: [],
    });
  });

  it("jam kosong → 23.59 sepanjang hari + jam_tidak_disebut", () => {
    const [p] = postprocess([task({ dueTime: null, dateExpression: "15/12", dueDate: "2026-12-15" })], ctx);
    expect(p!.allDay).toBe(true);
    expect(p!.dueAt).toBe("2026-12-15T16:59:00.000Z");
    expect(p!.reviewReasons).toContain("jam_tidak_disebut");
    expect(p!.needsReview).toBe(true);
  });

  it("parser yakin & beda dengan model → pakai parser, tandai ambigu", () => {
    // Model salah hitung "lusa" jadi besok.
    const [p] = postprocess(
      [task({ dueDate: "2026-12-08", dateExpression: "lusa jam 12 mlm", dueTime: "00:00" })],
      ctx,
    );
    expect(p!.dueAt).toBe("2026-12-09T16:59:00.000Z");
    expect(p!.reviewReasons).toContain("tanggal_ambigu");
    expect(p!.confidence.date).toBe(0.5);
    expect(p!.confidence.time).toBe(0.5);
  });

  it("'rabu depan' → selalu ambigu (D-08) meski model setuju", () => {
    const [p] = postprocess([task({ dueDate: "2026-12-16", dueTime: null, dateExpression: "rabu depan" })], ctx);
    expect(p!.dueAt).toBe("2026-12-16T16:59:00.000Z");
    expect(p!.reviewReasons).toContain("tanggal_ambigu");
  });

  it("tenggat lewat → tanggal_lewat", () => {
    const [p] = postprocess([task({ dueDate: "2026-12-01", dateExpression: null, sourceSpan: null })], ctx);
    expect(p!.reviewReasons).toEqual(["tanggal_lewat"]);
  });

  it("tanpa tanggal / judul → field_kosong; keyakinan rendah ditandai", () => {
    const [noDate, noTitle, unsure] = postprocess(
      [
        task({ dueDate: null, dueTime: null, dateExpression: "minggu depan" }),
        task({ title: "  " }),
        task({ confidence: { title: 0.5, course: 0.9, date: 0.9, time: 0.9 } }),
      ],
      ctx,
    );
    expect(noDate!.dueAt).toBeNull();
    expect(noDate!.reviewReasons).toEqual(expect.arrayContaining(["field_kosong", "tanggal_ambigu"]));
    expect(noTitle!.title).toBeNull();
    expect(noTitle!.reviewReasons).toContain("field_kosong");
    expect(unsure!.reviewReasons).toEqual(["keyakinan_rendah"]);
  });

  it(`maks ${MAX_PROPOSALS} usulan`, () => {
    expect(postprocess(Array.from({ length: 15 }, () => task()), ctx)).toHaveLength(MAX_PROPOSALS);
  });
});

describe("runTextExtraction", () => {
  const input = { captureId: "c1", text: "tugas PBO modul 4 dikumpul jumat jam 23.59", clientNow: NOW, timezone: "Asia/Jakarta" };
  const valid = JSON.stringify({ tasks: [task()] });

  it("prompt membawa waktu, hari & zona; hasil divalidasi", async () => {
    const provider = new ScriptedProvider([valid]);
    const res = await runTextExtraction(provider, input);
    expect(res.proposals).toHaveLength(1);
    expect(res.attempts).toBe(1);
    expect(res.promptVersion).toBe("v1");
    const user = provider.calls[0]!.user;
    expect(user).toContain("2026-12-07T14:05:00+07:00 (Senin, tanggal 2026-12-07)");
    expect(user).toContain("Asia/Jakarta");
    expect(user).toContain(input.text);
  });

  it("JSON invalid → retry sekali dengan pesan perbaikan", async () => {
    const provider = new ScriptedProvider(["bukan json", "```json\n" + valid + "\n```"]);
    const res = await runTextExtraction(provider, input);
    expect(res.attempts).toBe(2);
    expect(res.tokensIn).toBe(200);
    expect(provider.calls[1]!.user).toContain("Perbaiki");
  });

  it("invalid dua kali → AiBadOutputError", async () => {
    const provider = new ScriptedProvider(['{"tasks":[{"title":1}]}', '{"tasks":"x"}']);
    await expect(runTextExtraction(provider, input)).rejects.toBeInstanceOf(AiBadOutputError);
  });

  it("penyedia gagal → AiUnavailableError diteruskan", async () => {
    const provider = new ScriptedProvider([new AiUnavailableError("timeout")]);
    await expect(runTextExtraction(provider, input)).rejects.toBeInstanceOf(AiUnavailableError);
  });

  it("confidence di luar 0–1 dijepit, string kosong jadi null", async () => {
    const provider = new ScriptedProvider([
      JSON.stringify({ tasks: [task({ course: "", confidence: { title: 1.4, course: -1, date: 0.9, time: 0.9 } })] }),
    ]);
    const [p] = (await runTextExtraction(provider, input)).proposals;
    expect(p!.course).toBeNull();
    expect(p!.confidence.title).toBe(1);
    expect(p!.confidence.course).toBe(0);
  });
});

describe("prompt v1", () => {
  it("contoh few-shot tidak bocor dari split eval", () => {
    const lines = readFileSync(join(__dirname, "../../../eval/dataset/contoh.jsonl"), "utf8")
      .split("\n")
      .filter(Boolean)
      .map((l) => JSON.parse(l) as { input: string; split: string });
    const evalInputs = lines.filter((l) => l.split === "eval").map((l) => l.input);
    for (const input of evalInputs) {
      expect(SYSTEM_PROMPT_V1).not.toContain(input);
      expect(FEWSHOT_INPUTS_V1).not.toContain(input);
    }
    for (const shot of FEWSHOT_INPUTS_V1) expect(SYSTEM_PROMPT_V1).toContain(shot);
  });
});

describe("HeuristicProvider (emulator/demo)", () => {
  it("memisahkan beberapa tugas & membaca tanggal", async () => {
    const res = await runTextExtraction(new HeuristicProvider(), {
      ...input("UTS Statistika 15/12, kuis Kalkulus rabu depan"),
    });
    expect(res.proposals.map((p) => p.dueAt)).toEqual(["2026-12-15T16:59:00.000Z", "2026-12-16T16:59:00.000Z"]);
    expect(res.proposals[0]!.title).toBe("UTS Statistika");
  });

  it("pesan tanpa tugas → kosong", async () => {
    const res = await runTextExtraction(new HeuristicProvider(), input("Halo semua, terima kasih 🙏"));
    expect(res.proposals).toEqual([]);
  });

  function input(text: string) {
    return { captureId: "c1", text, clientNow: NOW, timezone: "Asia/Jakarta" };
  }
});

describe("runPhotoExtraction (S6)", () => {
  const photo = {
    captureId: "c2",
    image: { mimeType: "image/jpeg", base64: "AAAA" },
    ocrHint: "",
    clientNow: NOW,
    timezone: "Asia/Jakarta",
  };

  it("gambar dikirim ke model; sourceText = ocrText dari model", async () => {
    const provider = new ScriptedProvider([
      JSON.stringify({ ocrText: "TUGAS 2\nDeadline: 20 Des 2026 pukul 10.00", tasks: [task({ dateExpression: "20 Des 2026 pukul 10.00", dueDate: "2026-12-20", dueTime: "10:00" })] }),
    ]);
    const res = await runPhotoExtraction(provider, photo);
    expect(provider.calls[0]!.media).toEqual(photo.image);
    expect(provider.calls[0]!.user).toContain("Jenis masukan: foto");
    expect(res.sourceText).toBe("TUGAS 2\nDeadline: 20 Des 2026 pukul 10.00");
    expect(res.proposals[0]!.dueAt).toBe("2026-12-20T03:00:00.000Z");
  });

  it("tidak ada teks terbaca → sourceText kosong, tanpa usulan", async () => {
    const res = await runPhotoExtraction(new ScriptedProvider([JSON.stringify({ ocrText: null, tasks: [] })]), photo);
    expect(res.sourceText).toBe("");
    expect(res.proposals).toEqual([]);
  });

  it("heuristik memakai OCR perangkat (emulator)", async () => {
    const res = await runPhotoExtraction(new HeuristicProvider(), { ...photo, ocrHint: "Kuis Fisika besok jam 8 pagi" });
    expect(res.sourceText).toBe("Kuis Fisika besok jam 8 pagi");
    expect(res.proposals[0]!.dueAt).toBe("2026-12-08T01:00:00.000Z");
  });
});

describe("runVoiceExtraction (S7)", () => {
  const voice = { captureId: "c3", audio: { mimeType: "audio/aac", base64: "AAAA" }, clientNow: NOW, timezone: "Asia/Jakarta" };
  const spoken = "eh jangan lupa asistensi PKM kamis jam dua siang";

  it("audio dikirim ke model; sourceText = transcript", async () => {
    const provider = new ScriptedProvider([
      JSON.stringify({
        transcript: spoken,
        ocrText: null,
        tasks: [task({ title: "Asistensi", course: "PKM", dateExpression: "kamis jam dua siang", dueDate: "2026-12-10", dueTime: "14:00" })],
      }),
    ]);
    const res = await runVoiceExtraction(provider, voice);
    expect(provider.calls[0]!.media).toEqual(voice.audio);
    expect(provider.calls[0]!.user).toContain("Jenis masukan: suara");
    expect(res.sourceText).toBe(spoken);
    expect(res.proposals[0]!.dueAt).toBe("2026-12-10T07:00:00.000Z");
  });

  it("tanpa ucapan jelas → transkrip kosong", async () => {
    const res = await runVoiceExtraction(new ScriptedProvider([JSON.stringify({ transcript: null, tasks: [] })]), voice);
    expect(res.sourceText).toBe("");
  });

  it("heuristik tidak bisa mendengar → kosong (emulator)", async () => {
    const res = await runVoiceExtraction(new HeuristicProvider(), voice);
    expect(res.sourceText).toBe("");
    expect(res.proposals).toEqual([]);
  });
});
