import 'package:intl/intl.dart';

/// Format waktu sesuai docs/08-ui-ux.md §5. Butuh
/// `initializeDateFormatting('id_ID')` (dipanggil di bootstrap & test).
///
/// - ≤ 7 hari ke depan: "Hari ini 23.59", "Besok 07.00", "Jumat 23.59"
/// - Lebih jauh: "Sen, 21 Des 10.00" (+ tahun bila beda tahun)
/// - Lewat: "Terlambat 2 jam" / "Terlambat 3 hari"
String formatDue(DateTime dueAt, DateTime now) {
  final due = dueAt.toLocal();
  final local = now.toLocal();
  if (!due.isAfter(local)) {
    return 'Terlambat ${formatAgo(local.difference(due))}';
  }

  final today = DateTime(local.year, local.month, local.day);
  final dueDay = DateTime(due.year, due.month, due.day);
  final days = _calendarDaysBetween(today, dueDay);
  final time = formatTime(due);

  if (days == 0) return 'Hari ini $time';
  if (days == 1) return 'Besok $time';
  if (days < 7) return '${DateFormat('EEEE', 'id_ID').format(due)} $time';
  final pattern = due.year == local.year ? 'EEE, d MMM' : 'EEE, d MMM y';
  return '${DateFormat(pattern, 'id_ID').format(due)} $time';
}

/// Tanggal lengkap untuk layar detail: "Jumat, 11 Desember 2026 · 23.59".
String formatDueLong(DateTime dueAt) {
  final due = dueAt.toLocal();
  return '${DateFormat('EEEE, d MMMM y', 'id_ID').format(due)} · ${formatTime(due)}';
}

/// "23.59" — pemisah titik (format Indonesia).
String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

/// "5 menit", "2 jam", "3 hari".
String formatAgo(Duration d) {
  if (d.inDays >= 1) return '${d.inDays} hari';
  if (d.inHours >= 1) return '${d.inHours} jam';
  return '${d.inMinutes < 1 ? 1 : d.inMinutes} menit';
}

/// Selisih hari kalender (aman terhadap pergantian DST di zona lain).
int _calendarDaysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
