import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Konten yang dibagikan ke NOTS dari app lain (US-2.4, FR-13).
@immutable
class SharedPayload {
  const SharedPayload.text(String this.text) : imageBytes = null;
  const SharedPayload.image(Uint8List this.imageBytes) : text = null;

  final String? text;
  final Uint8List? imageBytes;

  bool get isImage => imageBytes != null;
}

/// Sumber share dari sistem — diabstraksi agar bisa dites.
abstract interface class ShareSource {
  /// Konten yang membuka app dari kondisi tertutup.
  Future<SharedPayload?> initial();

  /// Konten yang dibagikan saat app sudah berjalan.
  Stream<SharedPayload> get stream;
}

class SharingIntentShareSource implements ShareSource {
  final _plugin = ReceiveSharingIntent.instance;

  @override
  Future<SharedPayload?> initial() async {
    try {
      final files = await _plugin.getInitialMedia();
      final payload = await _toPayload(files);
      // Jangan proses ulang konten yang sama saat app dibuka lagi.
      await _plugin.reset();
      return payload;
    } on Object catch (e) {
      debugPrint('Share awal gagal dibaca: $e');
      return null;
    }
  }

  @override
  Stream<SharedPayload> get stream => _plugin
      .getMediaStream()
      .asyncMap(_toPayload)
      .where((p) => p != null)
      .cast<SharedPayload>();

  static Future<SharedPayload?> _toPayload(List<SharedMediaFile> files) async {
    if (files.isEmpty) return null;
    // Gambar diutamakan; teks (WhatsApp mengirim pesan sebagai text) sesudahnya.
    for (final f in files) {
      if (f.type == SharedMediaType.image) {
        try {
          return SharedPayload.image(await File(f.path).readAsBytes());
        } on Object {
          return null;
        }
      }
    }
    final text = files
        .where(
          (f) =>
              f.type == SharedMediaType.text || f.type == SharedMediaType.url,
        )
        .map((f) => f.path)
        .join('\n')
        .trim();
    return text.isEmpty ? null : SharedPayload.text(text);
  }
}

final shareSourceProvider = Provider<ShareSource?>((ref) => null);

/// Share yang menunggu diproses. Bertahan selama login (US-2.4: konten
/// tidak hilang saat pengguna harus masuk dulu).
class PendingShare extends Notifier<SharedPayload?> {
  @override
  SharedPayload? build() => null;

  void receive(SharedPayload payload) => state = payload;

  SharedPayload? take() {
    final p = state;
    state = null;
    return p;
  }
}

final pendingShareProvider = NotifierProvider<PendingShare, SharedPayload?>(
  PendingShare.new,
);
