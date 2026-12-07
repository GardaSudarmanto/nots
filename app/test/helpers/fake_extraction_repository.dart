import 'dart:async';

import 'package:nots/data/extraction/extraction_repository.dart';
import 'package:nots/domain/extraction.dart';

/// Repository ekstraksi palsu: mengembalikan usulan yang disiapkan test.
class FakeExtractionRepository implements ExtractionRepository {
  FakeExtractionRepository({this.proposals = const [], this.failure});

  List<ExtractionProposal> proposals;
  ExtractionFailure? failure;
  Quota quotaValue = Quota(used: 3, limit: 30, resetsAt: DateTime(2027, 1, 1));

  /// Bila diisi, ekstraksi menunggu completer ini (untuk menguji loading).
  Completer<void>? gate;

  final List<({String captureId, String text})> calls = [];

  /// Semua panggilan, termasuk jenis/asal/path foto.
  final List<
    ({
      String captureId,
      String type,
      CaptureOrigin origin,
      String text,
      String? storagePath,
    })
  >
  log = [];

  /// Teks hasil "OCR server" untuk ekstraksi foto (default: ocrHint).
  String? photoSourceText;

  /// Transkrip "server" untuk ekstraksi suara.
  String? transcript;

  @override
  Future<ExtractionResult> extractText({
    required String captureId,
    required String text,
    required DateTime now,
    CaptureOrigin origin = CaptureOrigin.inApp,
    CaptureKind kind = CaptureKind.text,
  }) async {
    calls.add((captureId: captureId, text: text));
    log.add((
      captureId: captureId,
      type: kind.name,
      origin: origin,
      text: text,
      storagePath: null,
    ));
    return _respond(captureId, text);
  }

  @override
  Future<ExtractionResult> extractMedia({
    required CaptureKind kind,
    required String captureId,
    required String storagePath,
    required DateTime now,
    String? ocrHint,
    CaptureOrigin origin = CaptureOrigin.inApp,
  }) async {
    final hint = ocrHint ?? '';
    calls.add((captureId: captureId, text: hint));
    log.add((
      captureId: captureId,
      type: kind.name,
      origin: origin,
      text: hint,
      storagePath: storagePath,
    ));
    return _respond(
      captureId,
      kind == CaptureKind.voice
          ? (transcript ?? '')
          : (photoSourceText ?? hint),
    );
  }

  Future<ExtractionResult> _respond(String captureId, String text) async {
    await gate?.future;
    final f = failure;
    if (f != null) {
      throw ExtractionException(
        f,
        quota: f == ExtractionFailure.quotaExceeded
            ? Quota(used: 30, limit: 30, resetsAt: DateTime(2027, 1, 1))
            : null,
      );
    }
    quotaValue = Quota(
      used: quotaValue.used + 1,
      limit: quotaValue.limit,
      resetsAt: quotaValue.resetsAt,
    );
    return ExtractionResult(
      captureId: captureId,
      sourceText: text,
      proposals: [
        for (final p in proposals)
          ExtractionProposal(
            id: '$captureId-${p.id}',
            title: p.title,
            course: p.course,
            dueAt: p.dueAt,
            allDay: p.allDay,
            needsReview: p.needsReview,
            reviewReasons: p.reviewReasons,
            sourceSpan: p.sourceSpan,
          ),
      ],
      quota: quotaValue,
    );
  }

  @override
  Future<Quota> quota() async => quotaValue;
}

ExtractionProposal proposal({
  required String id,
  String? title = 'Tugas',
  String? course,
  DateTime? dueAt,
  bool allDay = false,
  List<ReviewReason> reasons = const [],
  String? sourceSpan,
}) => ExtractionProposal(
  id: id,
  title: title,
  course: course,
  dueAt: dueAt,
  allDay: allDay,
  needsReview: reasons.isNotEmpty,
  reviewReasons: reasons,
  sourceSpan: sourceSpan,
);
