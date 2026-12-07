import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/core/utils/due_format.dart';

/// docs/08-ui-ux.md §5.
void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  final now = DateTime(2026, 12, 7, 14, 5); // Senin

  test('hari ini & besok', () {
    expect(formatDue(DateTime(2026, 12, 7, 23, 59), now), 'Hari ini 23.59');
    expect(formatDue(DateTime(2026, 12, 8, 7, 0), now), 'Besok 07.00');
  });

  test('≤ 7 hari memakai nama hari', () {
    expect(formatDue(DateTime(2026, 12, 11, 23, 59), now), 'Jumat 23.59');
    expect(formatDue(DateTime(2026, 12, 13, 9, 0), now), 'Minggu 09.00');
  });

  test('> 7 hari memakai tanggal singkat; beda tahun menyertakan tahun', () {
    expect(formatDue(DateTime(2026, 12, 21, 10, 0), now), 'Sen, 21 Des 10.00');
    expect(formatDue(DateTime(2027, 1, 4, 8, 0), now), 'Sen, 4 Jan 2027 08.00');
  });

  test('lewat tenggat', () {
    expect(formatDue(DateTime(2026, 12, 7, 12, 5), now), 'Terlambat 2 jam');
    expect(formatDue(DateTime(2026, 12, 7, 14, 0), now), 'Terlambat 5 menit');
    expect(formatDue(DateTime(2026, 12, 4, 14, 0), now), 'Terlambat 3 hari');
    expect(formatDue(now, now), 'Terlambat 1 menit');
  });

  test('format panjang untuk detail', () {
    expect(
      formatDueLong(DateTime(2026, 12, 11, 23, 59)),
      'Jumat, 11 Desember 2026 · 23.59',
    );
  });
}
