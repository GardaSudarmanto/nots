import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/extraction.dart';
import 'package:nots/domain/review_logic.dart';
import 'package:nots/domain/task.dart';

import '../helpers/fake_extraction_repository.dart';

void main() {
  final now = DateTime(2026, 12, 7, 8);

  ProposalDraft draftOf(ExtractionProposal p) => ProposalDraft.fromProposal(p);

  group('ProposalDraft.fromProposal', () {
    test('tanpa jam → allDay 23.59 & tetap Perlu dicek (US-3.4)', () {
      final d = draftOf(
        proposal(
          id: 'a',
          dueAt: DateTime(2026, 12, 15, 23, 59),
          allDay: true,
          reasons: [ReviewReason.noTime],
        ),
      );
      expect(d.allDay, isTrue);
      expect(d.dueAt, DateTime(2026, 12, 15, 23, 59));
      expect(d.needsReview, isTrue);
    });

    test('jam dipertahankan', () {
      final d = draftOf(proposal(id: 'a', dueAt: DateTime(2026, 12, 8, 7)));
      expect(d.hour, 7);
      expect(d.dueAt, DateTime(2026, 12, 8, 7));
      expect(d.needsReview, isFalse);
    });
  });

  group('membersihkan alasan saat pengguna mengecek', () {
    final base = draftOf(
      proposal(
        id: 'a',
        dueAt: DateTime(2026, 12, 16, 23, 59),
        allDay: true,
        reasons: [ReviewReason.ambiguousDate, ReviewReason.noTime],
      ),
    );

    test('pilih tanggal → ambigu hilang, jam tetap ditandai', () {
      final d = base.withDate(DateTime(2026, 12, 9));
      expect(d.reasons, [ReviewReason.noTime]);
      expect(d.dueAt, DateTime(2026, 12, 9, 23, 59));
    });

    test('pilih jam → semua selesai', () {
      final d = base.withTime(14, 0);
      expect(d.reasons, isEmpty);
      expect(d.dueAt, DateTime(2026, 12, 16, 14));
    });

    test('judul & tanggal diisi → field_kosong hilang', () {
      final empty = draftOf(
        proposal(id: 'b', title: null, reasons: [ReviewReason.missingField]),
      );
      final withTitle = empty.withTitle('Kuis');
      expect(withTitle.reasons, [
        ReviewReason.missingField,
      ], reason: 'tanggal belum');
      expect(withTitle.withDate(DateTime(2026, 12, 9)).reasons, isEmpty);
    });
  });

  group('canApprove (US-3.1)', () {
    final ok = draftOf(proposal(id: 'a', dueAt: DateTime(2026, 12, 9, 10)));
    final noDate = draftOf(
      proposal(id: 'b', reasons: [ReviewReason.missingField]),
    );

    test('butuh tanggal untuk semua yang dicentang', () {
      expect(canApprove([ok], now: now), isTrue);
      expect(canApprove([ok, noDate], now: now), isFalse);
      expect(blockingIssue(noDate, now: now), 'Pilih tanggal tenggat.');
      expect(
        canApprove([ok, noDate.copyWith(selected: false)], now: now),
        isTrue,
        reason: 'yang tidak dicentang diabaikan',
      );
    });

    test('tidak ada yang dicentang / judul kosong / tenggat lewat', () {
      expect(canApprove([ok.copyWith(selected: false)], now: now), isFalse);
      expect(canApprove([ok.withTitle('  ')], now: now), isFalse);
      final past = ok.withDate(DateTime(2026, 12, 6));
      expect(blockingIssue(past, now: now), contains('lewat'));
    });
  });

  test('toTaskDraft menandai AI & melewati pengingat yang sudah lewat', () {
    // Tenggat 5 jam lagi: "1 hari sebelum" sudah lewat.
    final d = draftOf(
      proposal(
        id: 'a',
        title: ' Kuis ',
        course: 'Kalkulus',
        dueAt: DateTime(2026, 12, 7, 13),
      ),
    );
    final t = d.toTaskDraft(
      offsets: const [1440, 180, 60],
      now: now,
      captureId: 'cap-1',
    );
    expect(t.reminderOffsetsMin, [180, 60]);
    expect(t.aiAssisted, isTrue);
    expect(t.captureId, 'cap-1');
    expect(t.source, TaskSource.text);
    expect(t.allDay, isFalse);
  });

  test('offsetUsable hanya menimbang usulan yang dicentang', () {
    final soon = draftOf(proposal(id: 'a', dueAt: DateTime(2026, 12, 7, 13)));
    final later = draftOf(proposal(id: 'b', dueAt: DateTime(2026, 12, 10, 13)));
    expect(offsetUsable(1440, [soon, later], now), isTrue);
    expect(
      offsetUsable(1440, [soon, later.copyWith(selected: false)], now),
      isFalse,
    );
  });
}
