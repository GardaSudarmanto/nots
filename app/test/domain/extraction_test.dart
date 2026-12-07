import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/extraction.dart';

void main() {
  group('parseExtractionResponse', () {
    final raw = <Object?, Object?>{
      'captureId': 'c1',
      'sourceText': 'UTS Statistika 15/12',
      'proposals': [
        {
          'id': 'c1-0',
          'title': 'UTS',
          'course': 'Statistika',
          'dueAt': '2026-12-15T16:59:00.000Z',
          'allDay': true,
          'confidence': {'title': 0.9, 'course': 0.9, 'date': 0.9, 'time': 0.5},
          'needsReview': true,
          'reviewReasons': ['jam_tidak_disebut', 'alasan_baru_dari_server'],
          'sourceSpan': 'UTS Statistika 15/12',
        },
        {
          'id': 'c1-1',
          'title': null,
          'course': null,
          'dueAt': null,
          'allDay': true,
          'confidence': {'title': 0, 'course': 0, 'date': 0, 'time': 0},
          'needsReview': true,
          'reviewReasons': ['field_kosong'],
          'sourceSpan': null,
        },
      ],
      'quota': {'used': 3, 'limit': 30, 'resetsAt': '2026-12-31T17:00:00.000Z'},
    };

    test('memetakan kontrak server', () {
      final r = parseExtractionResponse(raw);
      expect(r.captureId, 'c1');
      expect(r.proposals, hasLength(2));
      final p = r.proposals.first;
      expect(p.dueAt!.isUtc, isFalse);
      expect(p.dueAt!.toUtc(), DateTime.utc(2026, 12, 15, 16, 59));
      expect(p.allDay, isTrue);
      expect(p.reviewReasons, [
        ReviewReason.noTime,
      ], reason: 'alasan tak dikenal diabaikan (server lebih baru)');
      expect(r.proposals.last.dueAt, isNull);
      expect(r.quota.remaining, 27);
    });

    test('bentuk salah → FormatException', () {
      expect(
        () => parseExtractionResponse({'captureId': 1}),
        throwsFormatException,
      );
    });
  });

  test('failureFrom memetakan reason & kode', () {
    expect(
      failureFrom('resource-exhausted', 'QUOTA_EXCEEDED'),
      ExtractionFailure.quotaExceeded,
    );
    expect(
      failureFrom('resource-exhausted', 'RATE_LIMITED'),
      ExtractionFailure.rateLimited,
    );
    expect(
      failureFrom('internal', 'AI_BAD_OUTPUT'),
      ExtractionFailure.aiUnavailable,
    );
    expect(
      failureFrom('invalid-argument', 'TEXT_TOO_SHORT'),
      ExtractionFailure.textTooShort,
    );
    expect(failureFrom('unavailable', null), ExtractionFailure.offline);
    expect(failureFrom('unauthenticated', null), ExtractionFailure.appOutdated);
    expect(failureFrom('internal', null), ExtractionFailure.unknown);
    expect(ExtractionFailure.quotaExceeded.retryable, isFalse);
    expect(ExtractionFailure.offline.retryable, isTrue);
  });

  test('isoWithOffset menyertakan offset zona perangkat', () {
    final now = DateTime(2026, 12, 7, 14, 5, 9);
    final iso = isoWithOffset(now);
    expect(iso, startsWith('2026-12-07T14:05:09'));
    expect(iso, matches(RegExp(r'[+-]\d{2}:\d{2}$')));
    expect(DateTime.parse(iso).isAtSameMomentAs(now), isTrue);
  });
}
