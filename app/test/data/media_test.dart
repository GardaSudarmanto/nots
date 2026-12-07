import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nots/data/media/media.dart';

void main() {
  group('compressImageSync (US-2.3: ≤ 1.600 px)', () {
    test('foto lanskap besar → lebar 1.600, JPEG', () {
      final png = img.encodePng(img.Image(width: 3000, height: 2000));
      final out = compressImageSync(Uint8List.fromList(png))!;
      final decoded = img.decodeJpg(out)!;
      expect(decoded.width, 1600);
      expect(decoded.height, closeTo(1067, 1));
      expect(out.length, lessThan(kMaxUploadBytes));
    });

    test('foto potret → tinggi 1.600', () {
      final jpg = img.encodeJpg(img.Image(width: 1200, height: 2400));
      final decoded = img.decodeJpg(compressImageSync(jpg)!)!;
      expect(decoded.height, 1600);
      expect(decoded.width, 800);
    });

    test('foto kecil tidak diperbesar', () {
      final png = img.encodePng(img.Image(width: 640, height: 480));
      final decoded = img.decodeJpg(compressImageSync(png)!)!;
      expect((decoded.width, decoded.height), (640, 480));
    });

    test('bukan gambar → null', () {
      expect(compressImageSync(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });
}
