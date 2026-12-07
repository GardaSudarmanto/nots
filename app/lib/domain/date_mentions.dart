/// Penanda "N tanggal terdeteksi" di pratinjau foto (US-2.3). Hanya
/// menghitung PENYEBUTAN tanggal untuk umpan balik cepat; penafsiran tanggal
/// yang sebenarnya dilakukan server (docs/06 §4).
library;

final _patterns = <RegExp>[
  // 15/12, 15-12-2026
  RegExp(r'\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b'),
  // 21 Desember 2026, 20 des
  RegExp(
    r'\b\d{1,2}\s*(?:jan|feb|mar|apr|mei|jun|jul|agu|agt|ags|sep|okt|nov|des)[a-z]*\.?(?:\s+\d{4})?',
    caseSensitive: false,
  ),
  // besok, lusa, hari ini
  RegExp(r'\b(?:besok|lusa|hari ini)\b', caseSensitive: false),
  // nama hari (+ depan/ini)
  RegExp(
    r"\b(?:senin|selasa|rabu|kamis|jum'?at|sabtu|ahad)\b",
    caseSensitive: false,
  ),
];

/// Jumlah penyebutan tanggal yang tidak saling tumpang-tindih.
int countDateMentions(String text) {
  final taken = <(int, int)>[];
  var count = 0;
  for (final re in _patterns) {
    for (final m in re.allMatches(text)) {
      final overlaps = taken.any((r) => m.start < r.$2 && r.$1 < m.end);
      if (overlaps) continue;
      taken.add((m.start, m.end));
      count++;
    }
  }
  return count;
}
