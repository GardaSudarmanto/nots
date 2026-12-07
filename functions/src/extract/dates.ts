/**
 * Utilitas tanggal berbasis zona waktu IANA tanpa dependensi eksternal.
 * Tanggal lokal ditulis sebagai string `YYYY-MM-DD`, jam `HH:mm`.
 */

export interface LocalNow {
  /** `YYYY-MM-DD` di zona pengguna. */
  date: string;
  /** `HH:mm` di zona pengguna. */
  time: string;
  /** 0 = Minggu … 6 = Sabtu. */
  weekday: number;
}

export const WEEKDAYS_ID = ["Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu"] as const;

export function isValidTimeZone(tz: string): boolean {
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

function parts(instant: Date, timeZone: string) {
  const fmt = new Intl.DateTimeFormat("en-US", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hourCycle: "h23",
  });
  const p: Record<string, number> = {};
  for (const { type, value } of fmt.formatToParts(instant)) {
    if (type !== "literal") p[type] = Number(value);
  }
  return p as { year: number; month: number; day: number; hour: number; minute: number; second: number };
}

const pad = (n: number) => String(n).padStart(2, "0");

export function localNow(instant: Date, timeZone: string): LocalNow {
  const p = parts(instant, timeZone);
  const date = `${p.year}-${pad(p.month)}-${pad(p.day)}`;
  return {
    date,
    time: `${pad(p.hour)}:${pad(p.minute)}`,
    weekday: weekdayOf(date),
  };
}

/** Selisih zona terhadap UTC (ms) pada instan tertentu. */
function offsetMs(instant: Date, timeZone: string): number {
  const p = parts(instant, timeZone);
  const asUtc = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second);
  return asUtc - Math.floor(instant.getTime() / 1000) * 1000;
}

/** Tanggal + jam lokal di [timeZone] → instan UTC. */
export function zonedToUtc(date: string, time: string, timeZone: string): Date {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  const [hh, mm] = time.split(":").map(Number) as [number, number];
  const guess = Date.UTC(y, m - 1, d, hh, mm);
  let result = guess - offsetMs(new Date(guess), timeZone);
  // Ulangi sekali untuk kasus di sekitar pergantian DST.
  result = guess - offsetMs(new Date(result), timeZone);
  return new Date(result);
}

export function addDays(date: string, days: number): string {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  const t = new Date(Date.UTC(y, m - 1, d + days));
  return `${t.getUTCFullYear()}-${pad(t.getUTCMonth() + 1)}-${pad(t.getUTCDate())}`;
}

export function weekdayOf(date: string): number {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  return new Date(Date.UTC(y, m - 1, d)).getUTCDay();
}

export function isValidDate(y: number, m: number, d: number): boolean {
  if (m < 1 || m > 12 || d < 1) return false;
  const t = new Date(Date.UTC(y, m - 1, d));
  return t.getUTCMonth() === m - 1 && t.getUTCDate() === d;
}

export function ymd(y: number, m: number, d: number): string {
  return `${y}-${pad(m)}-${pad(d)}`;
}

/** Awal bulan berikutnya (00.00 lokal) — waktu reset kuota. */
export function startOfNextMonthUtc(instant: Date, timeZone: string): Date {
  const p = parts(instant, timeZone);
  const y = p.month === 12 ? p.year + 1 : p.year;
  const m = p.month === 12 ? 1 : p.month + 1;
  return zonedToUtc(ymd(y, m, 1), "00:00", timeZone);
}

/** Kunci bulan kuota `yyyy-MM` di zona pengguna. */
export function monthKey(instant: Date, timeZone: string): string {
  const p = parts(instant, timeZone);
  return `${p.year}-${pad(p.month)}`;
}
