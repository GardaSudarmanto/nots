import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:nots/data/media/media.dart';
import 'package:nots/data/media/voice.dart';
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
  final List<({String uid, String captureId, int bytes, String contentType})>
  uploads = [];

  @override
  Future<String> upload({
    required String uid,
    required String captureId,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  }) async {
    if (fail) throw Exception('offline');
    uploads.add((
      uid: uid,
      captureId: captureId,
      bytes: bytes.length,
      contentType: contentType,
    ));
    return 'captures/$uid/$captureId.$extension';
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

class FakeVoiceRecorder implements VoiceRecorder {
  MicPermission permission = MicPermission.granted;

  /// Null = rekaman gagal.
  RecordedAudio? next = RecordedAudio(
    bytes: Uint8List.fromList(List<int>.filled(256, 7)),
    duration: const Duration(seconds: 5),
  );
  bool recording = false;
  int starts = 0;
  int cancels = 0;
  int settingsOpened = 0;
  final _levels = StreamController<double>.broadcast();

  void emitLevel(double level) => _levels.add(level);

  @override
  Future<MicPermission> requestPermission() async => permission;

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<void> start() async {
    starts++;
    recording = true;
  }

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Future<RecordedAudio?> stop() async {
    recording = false;
    return next;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    recording = false;
  }
}
