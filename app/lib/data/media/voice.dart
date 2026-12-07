/// Perekam suara (US-2.2). Diabstraksi agar alur bisa dites tanpa mikrofon.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:record/record.dart';

/// Batas rekaman (US-2.2).
const kMaxRecording = Duration(minutes: 2);

enum MicPermission { granted, denied, permanentlyDenied }

@immutable
class RecordedAudio {
  const RecordedAudio({
    required this.bytes,
    required this.duration,
    this.contentType = 'audio/mp4',
    this.extension = 'm4a',
  });

  final Uint8List bytes;
  final Duration duration;
  final String contentType;
  final String extension;
}

abstract interface class VoiceRecorder {
  /// Meminta izin bila perlu.
  Future<MicPermission> requestPermission();

  /// Membuka pengaturan aplikasi (izin ditolak permanen).
  Future<void> openSettings();

  Future<void> start();

  /// Level suara 0–1, kira-kira tiap 100 ms selama merekam.
  Stream<double> get levels;

  /// Selesai merekam. Null bila tidak ada rekaman.
  Future<RecordedAudio?> stop();

  /// Batalkan & buang rekaman.
  Future<void> cancel();
}

/// AAC-LC 16 kHz mono 32 kbps → 2 menit ≈ 0,5 MB (batas unggah 3 MB).
class RecordVoiceRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();
  String? _path;
  DateTime? _startedAt;

  @override
  Future<MicPermission> requestPermission() async {
    final status = await ph.Permission.microphone.request();
    if (status.isGranted || status.isLimited) return MicPermission.granted;
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermission.permanentlyDenied;
    }
    return MicPermission.denied;
  }

  @override
  Future<void> openSettings() => ph.openAppSettings();

  @override
  Future<void> start() async {
    final dir = await getTemporaryDirectory();
    _path = '${dir.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
    _startedAt = DateTime.now();
    await _recorder.start(
      const RecordConfig(sampleRate: 16000, bitRate: 32000, numChannels: 1),
      path: _path!,
    );
  }

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      // dBFS (≈ -60…0) → 0…1.
      .map((a) => ((a.current + 50) / 50).clamp(0.0, 1.0));

  @override
  Future<RecordedAudio?> stop() async {
    final path = await _recorder.stop() ?? _path;
    final started = _startedAt;
    _path = null;
    _startedAt = null;
    if (path == null) return null;
    final file = File(path);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return RecordedAudio(
        bytes: bytes,
        duration: started == null
            ? Duration.zero
            : DateTime.now().difference(started),
      );
    } on Object {
      return null;
    } finally {
      unawaited(file.delete().then((_) {}, onError: (_) {}));
    }
  }

  @override
  Future<void> cancel() async {
    _path = null;
    _startedAt = null;
    await _recorder.cancel();
  }
}

final voiceRecorderProvider = Provider<VoiceRecorder>(
  (ref) => throw UnimplementedError('voiceRecorderProvider belum di-override'),
);
