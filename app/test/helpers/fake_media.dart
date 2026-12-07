import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:nots/data/media/media.dart';
import 'package:nots/data/share/share_intake.dart';

class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker([this.next]);

  /// Bytes yang dikembalikan; null = pengguna membatalkan.
  Uint8List? next;
  final List<PhotoSource> sources = [];

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    sources.add(source);
    return next;
  }
}

class FakeOcrService implements OcrService {
  FakeOcrService([this.text = '']);

  String text;
  int calls = 0;

  @override
  Future<String> recognize(Uint8List jpeg) async {
    calls++;
    return text;
  }
}

class FakeMediaUploader implements MediaUploader {
  bool fail = false;
  final List<({String uid, String captureId, int bytes})> uploads = [];

  @override
  Future<String> uploadCaptureImage({
    required String uid,
    required String captureId,
    required Uint8List jpeg,
  }) async {
    if (fail) throw Exception('offline');
    uploads.add((uid: uid, captureId: captureId, bytes: jpeg.length));
    return 'captures/$uid/$captureId.jpg';
  }
}

class FakeShareSource implements ShareSource {
  FakeShareSource([this.initialPayload]);

  SharedPayload? initialPayload;
  final _controller = StreamController<SharedPayload>.broadcast();

  void share(SharedPayload payload) => _controller.add(payload);

  @override
  Future<SharedPayload?> initial() async => initialPayload;

  @override
  Stream<SharedPayload> get stream => _controller.stream;
}

/// JPEG kecil sungguhan — kompresor di test adalah identitas.
final fakeJpeg = img.encodeJpg(img.Image(width: 8, height: 6));
