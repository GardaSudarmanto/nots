import 'package:flutter_test/flutter_test.dart';
import 'package:nots/core/utils/greeting.dart';

void main() {
  group('greetingFor', () {
    DateTime at(int h) => DateTime(2026, 12, 7, h);

    test('memakai nama depan', () {
      expect(greetingFor(at(8), name: 'Naya Putri'), 'Pagi, Naya');
    });

    test('tanpa nama hanya salam', () {
      expect(greetingFor(at(8)), 'Pagi');
      expect(greetingFor(at(8), name: '   '), 'Pagi');
    });

    test('batas jam', () {
      expect(greetingFor(at(3)), 'Malam');
      expect(greetingFor(at(4)), 'Pagi');
      expect(greetingFor(at(10)), 'Pagi');
      expect(greetingFor(at(11)), 'Siang');
      expect(greetingFor(at(14)), 'Siang');
      expect(greetingFor(at(15)), 'Sore');
      expect(greetingFor(at(17)), 'Sore');
      expect(greetingFor(at(18)), 'Malam');
      expect(greetingFor(at(23)), 'Malam');
    });
  });
}
