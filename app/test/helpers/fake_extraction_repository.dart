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

  @override
  Future<ExtractionResult> extractText({
    required String captureId,
    required String text,
    required DateTime now,
    CaptureOrigin origin = CaptureOrigin.inApp,
  }) async {
    calls.add((captureId: captureId, text: text));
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
