/**
 * Parser tanggal & jam rule-based untuk ekspresi bahasa Indonesia
 * (docs/06-spesifikasi-ai.md §4 langkah 2). Sengaja kecil dan konservatif:
 * dipakai untuk MEMERIKSA hasil model, bukan menggantikannya.
 */
import { addDays, isValidDate, weekdayOf, ymd } from "./dates";

export interface DateParse {
  /** `YYYY-MM-DD` atau null bila tidak ditemukan / tidak bisa dipastikan. */
  date: string | null;
  /** Ekspresi bisa ditafsirkan lebih dari satu cara (mis. "rabu depan", D-08). */
  ambiguous: boolean;
  /** Ada petunjuk tanggal (meski tidak bisa dipastikan). */
  found: boolean;
}

export interface TimeParse {
  /** `HH:mm` atau null. */
  time: string | null;
}

const DAYS: Record<string, number> = {
  minggu: 0,
  ahad: 0,
  senin: 1,
  selasa: 2,
  rabu: 3,
  kamis: 4,
  jumat: 5,
  sabtu: 6,
};

const MONTHS: Array<[string, number]> = [
  ["jan", 1],
  ["feb", 2],
  ["mar", 3],
  ["apr", 4],
  ["mei", 5],
  ["jun", 6],
  ["jul", 7],
  ["agu", 8],
  ["agt", 8],
  ["ags", 8],
  ["sep", 9],
  ["okt", 10],
  ["nov", 11],
  ["des", 12],
];

const NUMBER_WORDS: Record<string, number> = {
  satu: 1,
  dua: 2,
  tiga: 3,
  empat: 4,
  lima: 5,
  enam: 6,
  tujuh: 7,
  delapan: 8,
  sembilan: 9,
  sepuluh: 10,
  sebelas: 11,
  "dua belas": 12,
};

export function normalize(text: string): string {
  return ` ${text} `
    .toLowerCase()
    .replace(/jum'?at/g, "jumat")
    .replace(/\bmlm\b/g, "malam")
    .replace(/\bpgi\b/g, "pagi")
    .replace(/\b(bsk|besuk|bsok)\b/g, "besok")
    .replace(/\bjm\b/g, "jam")
    .replace(/\bpkl\b\.?/g, "pukul")
    .replace(/\btgl\b\.?/g, "tanggal")
    .replace(/\s+/g, " ");
}

/** Tahun terdekat (hari ini atau setelahnya) untuk tanggal tanpa tahun. */
function nearestFuture(today: string, m: number, d: number): string | null {
  const y = Number(today.slice(0, 4));
  for (const year of [y, y + 1]) {
    if (!isValidDate(year, m, d)) continue;
    const candidate = ymd(year, m, d);
    if (candidate >= today) return candidate;
  }
  return null;
}

function fullYear(raw: string | undefined): number | null {
  if (!raw) return null;
  const n = Number(raw);
  return raw.length === 2 ? 2000 + n : n;
}

export function parseDate(expression: string, today: string): DateParse {
  const s = normalize(expression);
  const found = new Set<string>();
  let ambiguous = false;
  let hint = false;

  // 1. "21 Desember 2026", "20 des", "5 jan."
  const monthRe = /\b(\d{1,2})\s*(jan|feb|mar|apr|mei|jun|jul|agu|agt|ags|sep|okt|nov|des)[a-z]*\.?(?:\s+(\d{4}))?/g;
  for (const m of s.matchAll(monthRe)) {
    hint = true;
    const day = Number(m[1]);
    const month = MONTHS.find(([p]) => p === m[2])?.[1] ?? 0;
    const year = fullYear(m[3]);
    const date = year
      ? isValidDate(year, month, day)
        ? ymd(year, month, day)
        : null
      : nearestFuture(today, month, day);
    if (date) found.add(date);
  }

  // 2. "15/12", "15-12-2026" (titik tidak dipakai: bentrok dengan jam "23.59").
  const numericRe = /\b(\d{1,2})[/-](\d{1,2})(?:[/-](\d{2}|\d{4}))?\b/g;
  for (const m of s.matchAll(numericRe)) {
    hint = true;
    const day = Number(m[1]);
    const month = Number(m[2]);
    const year = fullYear(m[3]);
    const date = year
      ? isValidDate(year, month, day)
        ? ymd(year, month, day)
        : null
      : nearestFuture(today, month, day);
    if (date) found.add(date);
  }

  // Tanggal eksplisit menang atas nama hari ("Senin, 21 Desember").
  if (found.size > 0) {
    const sorted = [...found].sort();
    return { date: sorted[0]!, ambiguous: sorted.length > 1, found: true };
  }

  // 3. Relatif sederhana.
  if (/\b(hari ini|nanti|malam ini|sore ini|siang ini|pagi ini|sekarang)\b/.test(s)) {
    hint = true;
    found.add(today);
  }
  if (/\blusa\b/.test(s)) {
    hint = true;
    found.add(addDays(today, 2));
  }
  if (/\bbesok\b/.test(s)) {
    hint = true;
    found.add(addDays(today, 1));
  }

  // 4. Nama hari. "minggu" sebagai NAMA HARI hanya bila tidak diikuti
  //    keterangan pekan ("minggu depan", "minggu ini", "minggu ke-3").
  const weekday = weekdayOf(today);
  const mondayIndex = (weekday + 6) % 7;
  const thisMonday = addDays(today, -mondayIndex);
  const dayRe = /\b(hari\s+)?(senin|selasa|rabu|kamis|jumat|sabtu|minggu|ahad)\b(?:\s+(minggu|pekan))?(?:\s+(depan|ini|lalu)\b)?/g;
  for (const m of s.matchAll(dayRe)) {
    const [, hari, name, weekWord, qualifier] = m;
    if (name === "minggu" && !hari && !weekWord) {
      // "minggu depan/ini/lalu" & "minggu ke-3" = PEKAN, bukan hari Minggu.
      if (qualifier || /^\s*ke\b/.test(s.slice(m.index + m[0].length))) continue;
    }
    hint = true;
    const target = DAYS[name!]!;
    const targetIndex = (target + 6) % 7; // Senin = 0
    if (qualifier === "depan") {
      found.add(addDays(thisMonday, 7 + targetIndex));
      ambiguous = true; // D-08: "rabu depan" bisa berarti rabu terdekat
    } else if (qualifier === "ini") {
      found.add(addDays(thisMonday, targetIndex));
    } else if (qualifier === "lalu") {
      found.add(addDays(thisMonday, targetIndex - 7));
    } else {
      const delta = (target - weekday + 7) % 7 || 7;
      found.add(addDays(today, delta));
    }
  }

  // 5. "minggu depan" / "pekan depan" tanpa hari → tidak bisa dipastikan.
  if (found.size === 0 && /\b(minggu|pekan) depan\b|\bakhir (bulan|minggu|pekan)\b/.test(s)) {
    return { date: null, ambiguous: true, found: true };
  }

  if (found.size === 0) return { date: null, ambiguous: false, found: hint };
  const [first] = [...found].sort();
  return { date: first!, ambiguous: ambiguous || found.size > 1, found: true };
}

type Period = "pagi" | "siang" | "sore" | "malam" | null;

function applyPeriod(hour: number, minute: number, period: Period): string | null {
  if (hour === 24 || (hour === 12 && period === "malam")) return "23:59";
  let h = hour;
  if (period === "siang" && h < 11) h += 12;
  if (period === "sore" && h < 12) h += 12;
  if (period === "malam" && h >= 5 && h < 12) h += 12;
  if (h > 23 || minute > 59) return null;
  return `${String(h).padStart(2, "0")}:${String(minute).padStart(2, "0")}`;
}

function periodAfter(s: string, index: number): Period {
  const m = /^\s*(?:[.:]\d{2})?\s*(?:wib|wita|wit)?\s*(pagi|subuh|siang|sore|malam)\b/.exec(s.slice(index));
  if (!m) return null;
  return m[1] === "subuh" ? "pagi" : (m[1] as Period);
}

export function parseTime(expression: string): TimeParse {
  const s = normalize(expression);

  if (/\btengah malam\b/.test(s)) return { time: "23:59" };

  // "jam 7", "pukul 10.00", "jam 23:59 wib", "jam 12 malam"
  const numeric = /\b(?:jam|pukul)\s*(\d{1,2})(?:[.:](\d{2}))?/.exec(s);
  if (numeric) {
    const period = periodAfter(s, numeric.index + numeric[0].length);
    return { time: applyPeriod(Number(numeric[1]), Number(numeric[2] ?? 0), period) };
  }

  // "jam dua siang", "jam setengah tiga sore"
  const words = Object.keys(NUMBER_WORDS).sort((a, b) => b.length - a.length).join("|");
  const worded = new RegExp(`\\b(?:jam|pukul)\\s+(setengah\\s+)?(${words})\\b`).exec(s);
  if (worded) {
    let hour = NUMBER_WORDS[worded[2]!]!;
    let minute = 0;
    if (worded[1]) {
      hour -= 1;
      minute = 30;
    }
    const period = periodAfter(s, worded.index + worded[0].length);
    return { time: applyPeriod(hour, minute, period) };
  }

  // "23.59", "10:00" tanpa kata "jam".
  const bare = /\b([01]?\d|2[0-4])[.:]([0-5]\d)\b/.exec(s);
  if (bare) {
    const period = periodAfter(s, bare.index + bare[0].length);
    return { time: applyPeriod(Number(bare[1]), Number(bare[2]), period) };
  }

  return { time: null };
}
