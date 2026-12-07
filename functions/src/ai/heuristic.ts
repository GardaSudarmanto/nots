import { parseDate, parseTime } from "../extract/dateParser";
import { type AiProvider, type AiRequest, type AiResponse, AiUnavailableError } from "./provider";

const KEYWORDS =
  "kuis|quiz|tugas|tubes|uts|uas|ujian|laporan|laprak|presentasi|asistensi|pengumpulan|resume|praktikum|responsi|makalah|proposal|essay|esai|deadline";
const KEYWORD_RE = new RegExp(`\\b(${KEYWORDS})\\b`, "i");
const SPLIT_RE = new RegExp(`[\\n;]+|[,.]\\s+(?=(?:dan |sama |juga |terus )?(?:${KEYWORDS})\\b)|\\s+(?:dan|sama)\\s+(?=(?:${KEYWORDS})\\b)`, "i");
const DATE_WORDS =
  /^(besok|lusa|hari|ini|depan|nanti|senin|selasa|rabu|kamis|jumat|jum'at|sabtu|minggu|jam|pukul|pkl|tgl|tanggal|paling|lambat|dikumpul|dikumpulin|dikumpulkan|di|ya|deadline|\d.*)$/i;

/**
 * Penyedia NON-AI berbasis aturan. Dipakai di emulator (demo tanpa kredensial)
 * dan sebagai batas bawah di laporan eval. Bukan untuk produksi.
 */
export class HeuristicProvider implements AiProvider {
  readonly id = "heuristic";

  async generate(req: AiRequest): Promise<AiResponse> {
    if (!req.context) throw new AiUnavailableError("heuristic butuh context");
    // Foto/suara: heuristik tidak bisa membaca gambar/audio — memakai teks
    // petunjuk dari perangkat (OCR ML Kit; suara: kosong). Hanya emulator/demo.
    const { text, localDate, mediaKind } = req.context;
    const tasks = text
      .split(SPLIT_RE)
      .map((s) => s.trim())
      .filter((s) => KEYWORD_RE.test(s))
      .slice(0, 10)
      .map((segment) => {
        const date = parseDate(segment, localDate);
        const time = parseTime(segment);
        return {
          title: titleFrom(segment),
          course: null,
          dueDate: date.date,
          dueTime: time.time,
          dateExpression: segment,
          confidence: {
            title: 0.6,
            course: 0.3,
            date: date.date ? (date.ambiguous ? 0.5 : 0.8) : 0.2,
            time: time.time ? 0.8 : 0.5,
          },
          sourceSpan: segment,
        };
      });
    return {
      text: JSON.stringify({
        transcript: mediaKind === "voice" ? text : null,
        ocrText: mediaKind === "photo" ? text : null,
        tasks,
      }),
      tokensIn: 0,
      tokensOut: 0,
      model: "heuristic",
    };
  }
}

function titleFrom(segment: string): string {
  const words = segment.replace(/[^\p{L}\p{N}\s'-]/gu, " ").split(/\s+/).filter(Boolean);
  const start = words.findIndex((w) => KEYWORD_RE.test(w));
  const picked: string[] = [];
  for (const w of words.slice(Math.max(0, start))) {
    if (picked.length > 0 && DATE_WORDS.test(w)) break;
    picked.push(w);
    if (picked.length === 4) break;
  }
  const title = picked.join(" ");
  return title.charAt(0).toUpperCase() + title.slice(1);
}
