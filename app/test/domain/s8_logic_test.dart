import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/battery_tips.dart';
import 'package:nots/domain/extraction.dart';
import 'package:nots/domain/review_logic.dart';

import '../helpers/fake_extraction_repository.dart';

void main() {
  group('tipsFor (US-1.3)', () {
    test('alias merek → panduan induk', () {
      expect(tipsFor('Redmi').brand, 'Xiaomi / Redmi / POCO');
      expect(tipsFor('POCO').hasAutostart, isTrue);
      expect(tipsFor('Infinix').brand, 'Infinix / Tecno / itel');
      expect(tipsFor('HONOR').brand, 'Huawei / Honor');
    });

    test('merek tak dikenal → panduan umum, tidak agresif', () {
      final t = tipsFor('Google');
      expect(t.aggressive, isFalse);
      expect(t.steps, isNotEmpty);
      expect(tipsFor('').brand, 'Android');
    });
  });

  group('editedFields (proxy akurasi)', () {
    final p = proposal(
      id: '0',
      title: 'Laporan',
      course: 'Fisika',
      dueAt: DateTime(2026, 12, 10, 14),
    );

    test('tanpa perubahan → kosong', () {
      expect(editedFields(p, ProposalDraft.fromProposal(p)), isEmpty);
    });

    test('ubah tanggal & jam & judul', () {
      final d = ProposalDraft.fromProposal(p)
          .withDate(DateTime(2026, 12, 11))
          .withTime(9, 0)
          .withTitle('Laporan Praktikum');
      expect(editedFields(p, d), {'title', 'date', 'time'});
    });

    test('menambah jam pada usulan tanpa jam = edit jam', () {
      final allDay = proposal(
        id: '1',
        dueAt: DateTime(2026, 12, 10, 23, 59),
        allDay: true,
        reasons: const [ReviewReason.noTime],
      );
      final d = ProposalDraft.fromProposal(allDay).withTime(10, 0);
      expect(editedFields(allDay, d), {'time'});
    });
  });
}
