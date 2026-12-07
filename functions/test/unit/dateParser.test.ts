import { describe, expect, it } from "vitest";

import { parseDate, parseTime } from "../../src/extract/dateParser";
import { addDays, localNow, monthKey, startOfNextMonthUtc, zonedToUtc } from "../../src/extract/dates";

// Senin, 7 Des 2026 (asumsi docs/06 §5).
const TODAY = "2026-12-07";

describe("parseDate", () => {
  it.each([
    ["besok pagi", "2026-12-08"],
    ["bsk jam 7", "2026-12-08"],
    ["lusa jam 12 mlm", "2026-12-09"],
    ["hari ini jam 5 sore", "2026-12-07"],
    ["jumat jam 23.59", "2026-12-11"],
    ["jum'at", "2026-12-11"],
    ["senin", "2026-12-14"], // bukan hari ini
    ["kamis jam dua siang", "2026-12-10"],
    ["15/12", "2026-12-15"],
    ["5/1", "2027-01-05"], // tanpa tahun → terdekat di masa depan
    ["15-12-2026", "2026-12-15"],
    ["Senin, 21 Desember 2026 pukul 10.00 WIB", "2026-12-21"],
    ["20 des", "2026-12-20"],
    ["tgl 3 jan", "2027-01-03"],
    ["rabu ini", "2026-12-09"],
    ["hari minggu", "2026-12-13"],
  ])("%s → %s", (expr, expected) => {
    expect(parseDate(expr, TODAY).date).toBe(expected);
  });

  it("'<hari> depan' = minggu berikutnya dan ditandai ambigu (D-08)", () => {
    const r = parseDate("kuis kalkulus rabu depan", TODAY);
    expect(r.date).toBe("2026-12-16");
    expect(r.ambiguous).toBe(true);
    expect(parseDate("rabu minggu depan", TODAY).date).toBe("2026-12-16");
  });

  it("'minggu depan' tanpa hari → tidak bisa dipastikan", () => {
    expect(parseDate("Presentasi kelompok minggu depan", TODAY)).toEqual({
      date: null,
      ambiguous: true,
      found: true,
    });
  });

  it("tanpa petunjuk tanggal → null", () => {
    expect(parseDate("sebelum kelas", TODAY)).toEqual({ date: null, ambiguous: false, found: false });
  });

  it("tanggal tidak valid diabaikan; jam 23.59 bukan tanggal", () => {
    expect(parseDate("31/2", TODAY).date).toBeNull();
    expect(parseDate("jam 23.59", TODAY).date).toBeNull();
  });

  it("dua tanggal berbeda → ambigu", () => {
    expect(parseDate("besok atau lusa", TODAY).ambiguous).toBe(true);
  });
});

describe("parseTime", () => {
  it.each([
    ["jam 7", "07:00"],
    ["besok pagi jam 7", "07:00"],
    ["jam 12 malam", "23:59"],
    ["jam 12 mlm", "23:59"],
    ["24.00", "23:59"],
    ["tengah malam", "23:59"],
    ["jam 12 siang", "12:00"],
    ["jam 2 siang", "14:00"],
    ["jam dua siang", "14:00"],
    ["jam setengah tiga sore", "14:30"],
    ["jam 7 malam", "19:00"],
    ["jam 4 sore", "16:00"],
    ["pukul 10.00 WIB", "10:00"],
    ["pkl 08:30", "08:30"],
    ["dikumpul jumat 23.59", "23:59"],
    ["jam 23:59 wib", "23:59"],
  ])("%s → %s", (expr, expected) => {
    expect(parseTime(expr).time).toBe(expected);
  });

  it("tanpa jam → null (termasuk 'sebelum kelas', 'besok pagi')", () => {
    expect(parseTime("sebelum kelas").time).toBeNull();
    expect(parseTime("besok pagi").time).toBeNull();
    expect(parseTime("15/12").time).toBeNull();
  });
});

describe("dates", () => {
  it("zonedToUtc memakai zona pengguna", () => {
    expect(zonedToUtc("2026-12-11", "23:59", "Asia/Jakarta").toISOString()).toBe("2026-12-11T16:59:00.000Z");
    expect(zonedToUtc("2026-12-11", "23:59", "Asia/Makassar").toISOString()).toBe("2026-12-11T15:59:00.000Z");
    expect(zonedToUtc("2026-12-11", "23:59", "Asia/Jayapura").toISOString()).toBe("2026-12-11T14:59:00.000Z");
  });

  it("localNow & monthKey mengikuti zona, bukan UTC", () => {
    const instant = new Date("2026-12-31T18:00:00Z"); // 1 Jan 01.00 WIB
    expect(localNow(instant, "Asia/Jakarta")).toEqual({ date: "2027-01-01", time: "01:00", weekday: 5 });
    expect(monthKey(instant, "Asia/Jakarta")).toBe("2027-01");
    expect(monthKey(instant, "UTC")).toBe("2026-12");
  });

  it("addDays melewati batas bulan/tahun", () => {
    expect(addDays("2026-12-30", 3)).toBe("2027-01-02");
    expect(addDays("2026-03-01", -1)).toBe("2026-02-28");
  });

  it("reset kuota = 1 bulan berikutnya 00.00 lokal", () => {
    expect(startOfNextMonthUtc(new Date("2026-12-07T07:05:00Z"), "Asia/Jakarta").toISOString()).toBe(
      "2026-12-31T17:00:00.000Z",
    );
  });
});
