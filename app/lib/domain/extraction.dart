/// Hasil ekstraksi AI — kontrak `extractTasks` (docs/07-api.md).
/// UI Tinjau Hasil dibangun di Sprint 5; Sprint 4 menyiapkan model & klien.
library;

/// Alasan usulan perlu dicek pengguna (docs/06 §4).
enum ReviewReason {
  ambiguousDate('tanggal_ambigu', 'Tanggal bisa ditafsirkan lain'),
  noTime('jam_tidak_disebut', 'Jam tidak disebut'),
  pastDate('tanggal_lewat', 'Tanggalnya sudah lewat'),
  lowConfidence('keyakinan_rendah', 'AI kurang yakin'),
  missingField('field_kosong', 'Ada yang belum terisi');

  const ReviewReason(this.wire, this.label);
  final String wire;
  final String label;

  static ReviewReason? fromWire(Object? v) {
    for (final r in values) {
      if (r.wire == v) return r;
    }
    return null;
  }
}

class ExtractionProposal {
  const ExtractionProposal({
    required this.id,
    required this.title,
    required this.course,
    required this.dueAt,
    required this.allDay,
    required this.needsReview,
    required this.reviewReasons,
    this.sourceSpan,
  });

  final String id;
  final String? title;
  final String? course;

  /// Waktu lokal perangkat (dikonversi dari ISO UTC).
  final DateTime? dueAt;
  final bool allDay;
  final bool needsReview;
  final List<ReviewReason> reviewReasons;
  final String? sourceSpan;
}

class Quota {
  const Quota({
    required this.used,
    required this.limit,
    required this.resetsAt,
  });

  final int used;
  final int limit;
  final DateTime resetsAt;

  int get remaining => (limit - used).clamp(0, limit);
}

class ExtractionResult {
  const ExtractionResult({
    required this.captureId,
    required this.sourceText,
    required this.proposals,
    required this.quota,
  });

  final String captureId;
  final String sourceText;
  final List<ExtractionProposal> proposals;
  final Quota quota;
}

/// Kegagalan yang dibedakan UI (docs/07 tabel error).
enum ExtractionFailure {
  textTooShort('Teksnya terlalu pendek.'),
  textTooLong('Teksnya terlalu panjang (maks. 5.000 karakter).'),
  quotaExceeded('Kuota AI bulan ini habis. Kamu tetap bisa mengisi manual.'),
  rateLimited('Pelan-pelan dulu ya, coba lagi sebentar.'),
  aiUnavailable('AI lagi sibuk. Coba lagi atau isi manual.'),
  offline(
    'Butuh internet untuk membaca pesan dengan AI. Isi manual bisa offline.',
  ),
  appOutdated('Perbarui aplikasi NOTS untuk memakai AI.'),
  unknown('Ada yang salah. Coba lagi atau isi manual.');

  const ExtractionFailure(this.message);
  final String message;

  /// Pengguna bisa langsung mencoba lagi.
  bool get retryable =>
      this == rateLimited ||
      this == aiUnavailable ||
      this == offline ||
      this == unknown;
}

class ExtractionException implements Exception {
  const ExtractionException(this.failure, {this.quota});

  final ExtractionFailure failure;
  final Quota? quota;

  @override
  String toString() => 'ExtractionException(${failure.name})';
}

/// Memetakan error callable → [ExtractionFailure]. [code] = kode
/// `FirebaseFunctionsException`, [reason] = `details.reason` dari server.
ExtractionFailure failureFrom(String code, String? reason) {
  switch (reason) {
    case 'TEXT_TOO_SHORT':
      return ExtractionFailure.textTooShort;
    case 'TEXT_TOO_LONG':
      return ExtractionFailure.textTooLong;
    case 'QUOTA_EXCEEDED':
      return ExtractionFailure.quotaExceeded;
    case 'RATE_LIMITED':
      return ExtractionFailure.rateLimited;
    case 'AI_UNAVAILABLE':
    case 'AI_BAD_OUTPUT':
      return ExtractionFailure.aiUnavailable;
    case 'APP_CHECK':
      return ExtractionFailure.appOutdated;
  }
  return switch (code) {
    'unavailable' || 'deadline-exceeded' => ExtractionFailure.offline,
    // App Check ditolak sebelum handler → tanpa reason.
    'unauthenticated' || 'failed-precondition' => ExtractionFailure.appOutdated,
    'resource-exhausted' => ExtractionFailure.rateLimited,
    _ => ExtractionFailure.unknown,
  };
}

Quota parseQuota(Map<Object?, Object?> m) => Quota(
  used: (m['used'] as num).toInt(),
  limit: (m['limit'] as num).toInt(),
  resetsAt: DateTime.parse(m['resetsAt'] as String).toLocal(),
);

/// Parse respons `extractTasks`. Melempar [FormatException] bila bentuknya
/// tidak sesuai kontrak.
ExtractionResult parseExtractionResponse(Map<Object?, Object?> m) {
  try {
    final proposals = (m['proposals'] as List).cast<Map<Object?, Object?>>();
    return ExtractionResult(
      captureId: m['captureId'] as String,
      sourceText: m['sourceText'] as String,
      quota: parseQuota((m['quota'] as Map).cast<Object?, Object?>()),
      proposals: [
        for (final p in proposals)
          ExtractionProposal(
            id: p['id'] as String,
            title: p['title'] as String?,
            course: p['course'] as String?,
            dueAt: p['dueAt'] == null
                ? null
                : DateTime.parse(p['dueAt'] as String).toLocal(),
            allDay: p['allDay'] as bool,
            needsReview: p['needsReview'] as bool,
            reviewReasons: [
              for (final r in (p['reviewReasons'] as List? ?? const []))
                ?ReviewReason.fromWire(r),
            ],
            sourceSpan: p['sourceSpan'] as String?,
          ),
      ],
    );
  } on TypeError catch (e) {
    throw FormatException('Respons extractTasks tidak sesuai kontrak: $e');
  }
}

/// ISO 8601 dengan offset zona perangkat, mis. `2026-12-07T14:05:00+07:00`.
String isoWithOffset(DateTime local) {
  String two(int n) => n.abs().toString().padLeft(2, '0');
  final l = local.toLocal();
  final off = l.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final mins = off.inMinutes.abs();
  return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)}'
      'T${two(l.hour)}:${two(l.minute)}:${two(l.second)}'
      '$sign${two(mins ~/ 60)}:${two(mins % 60)}';
}
