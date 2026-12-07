import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/date_mentions.dart';

void main() {
  test('menghitung penyebutan tanggal tanpa tumpang-tindih', () {
    expect(countDateMentions(''), 0);
    expect(countDateMentions('Halo semua, terima kasih'), 0);
    expect(countDateMentions('UTS Statistika 15/12'), 1);
    expect(countDateMentions('Deadline: 20 Desember 2026 pukul 10.00'), 1);
    expect(countDateMentions('kuis besok, laporan lusa'), 2);
    expect(countDateMentions('Kuis Kalkulus rabu depan; UTS 15-12-2026'), 2);
    expect(countDateMentions("Jum'at, 21 Des"), 2);
  });
}
