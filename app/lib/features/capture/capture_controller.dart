import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/clock.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/media/media.dart';
import '../../data/tasks/task_providers.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/extraction.dart';
import '../../domain/review_logic.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';

/// Batas teks (docs/07; server memvalidasi ulang).
const kCaptureMinChars = 5;
const kCaptureMaxChars = 5000;

enum CapturePhase { editing, analyzing, failed, reviewing }

/// Foto (US-2.3) atau rekaman suara (US-2.2) yang sedang ditangkap.
class CaptureMedia {
  const CaptureMedia({
    required this.bytes,
    required this.contentType,
    required this.extension,
    this.deviceText = '',
    this.duration,
    this.storagePath,
  });

  /// Foto: JPEG terkompres (≤ 1.600 px). Suara: AAC (.m4a).
  final Uint8List bytes;
  final String contentType;
  final String extension;

  /// Foto: hasil OCR perangkat saat dipilih (sebelum diedit).
  final String deviceText;

  /// Suara: lama rekaman.
  final Duration? duration;

  /// Terisi setelah diunggah — tidak diunggah ulang saat "Coba lagi".
  final String? storagePath;

  CaptureMedia uploaded(String path) => CaptureMedia(
    bytes: bytes,
    contentType: contentType,
    extension: extension,
    deviceText: deviceText,
    duration: duration,
    storagePath: path,
  );
}

/// Satu sesi Tangkap → Konfirmasi. Hidup lintas layar Tangkap & Tinjau
/// Hasil; dimulai ulang dari tab Buat, dari share, dan setelah disetujui.
class CaptureState {
  const CaptureState({
    required this.captureId,
    this.kind = CaptureKind.text,
    this.origin = CaptureOrigin.inApp,
    this.text = '',
    this.media,
    this.phase = CapturePhase.editing,
    this.failure,
    this.result,
    this.drafts = const [],
    this.offsets = const {...kDefaultReminderOffsets},
    this.lastQuota,
  });

  /// Tetap sama selama sesi → edit teks lalu ekstrak ulang = re-extract
  /// gratis ≤ 10 menit (FR-16). Foto baru = captureId baru.
  final String captureId;
  final CaptureKind kind;
  final CaptureOrigin origin;

  /// Teks tempel/share, teks terdeteksi dari foto, atau transkrip suara
  /// (bisa diedit).
  final String text;
  final CaptureMedia? media;
  final CapturePhase phase;
  final ExtractionFailure? failure;
  final ExtractionResult? result;
  final List<ProposalDraft> drafts;

  /// Pilihan pengingat untuk semua usulan (US-3.2).
  final Set<int> offsets;
  final Quota? lastQuota;

  int get length => text.trim().length;
  bool get tooLong => length > kCaptureMaxChars;
  bool get canSubmit {
    if (phase == CapturePhase.analyzing || tooLong) return false;
    // Foto/suara: server membaca medianya sendiri, teks boleh kosong.
    if (kind != CaptureKind.text && result == null) return media != null;
    return length >= kCaptureMinChars;
  }

  /// Usulan yang ada masih sesuai teks sekarang (transkrip/OCR belum diedit)
  /// → Tinjau Hasil bisa dibuka tanpa memanggil AI lagi.
  bool get resultIsCurrent =>
      result != null && text.trim() == result!.sourceText.trim();

  /// Sumber tugas yang disimpan (dok 05).
  TaskSource get taskSource => switch ((kind, origin)) {
    (CaptureKind.text, CaptureOrigin.inApp) => TaskSource.text,
    (CaptureKind.text, CaptureOrigin.share) => TaskSource.shareText,
    (CaptureKind.photo, CaptureOrigin.inApp) => TaskSource.photo,
    (CaptureKind.photo, CaptureOrigin.share) => TaskSource.shareImage,
    (CaptureKind.voice, _) => TaskSource.voice,
  };

  CaptureState copyWith({
    String? text,
    CaptureMedia? media,
    CapturePhase? phase,
    ExtractionFailure? failure,
    bool clearFailure = false,
    ExtractionResult? result,
    List<ProposalDraft>? drafts,
    Set<int>? offsets,
    Quota? lastQuota,
  }) => CaptureState(
    captureId: captureId,
    kind: kind,
    origin: origin,
    text: text ?? this.text,
    media: media ?? this.media,
    phase: phase ?? this.phase,
    failure: clearFailure ? null : (failure ?? this.failure),
    result: result ?? this.result,
    drafts: drafts ?? this.drafts,
    offsets: offsets ?? this.offsets,
    lastQuota: lastQuota ?? this.lastQuota,
  );
}

class CaptureController extends Notifier<CaptureState> {
  @override
  CaptureState build() => CaptureState(captureId: newCaptureId());

  /// Awal sesi untuk `seconds_since_capture_start` (docs/11). Diatur saat
  /// tangkapan pertama dianalisis — bukan saat layar dibuka.
  DateTime? _startedAt;
  String? _startedCaptureId;

  /// Detik sejak tangkapan pertama dikirim sampai sekarang (null bila belum).
  int? secondsSinceStart() {
    final s = _startedAt;
    if (s == null) return null;
    return ref.read(clockProvider)().difference(s).inSeconds;
  }

  CaptureType get _type => switch (state.kind) {
    CaptureKind.text => CaptureType.text,
    CaptureKind.photo => CaptureType.photo,
    CaptureKind.voice => CaptureType.voice,
  };

  void _logStart() {
    if (_startedCaptureId == state.captureId) return;
    if (state.result == null) {
      _startedCaptureId = state.captureId;
      _startedAt = ref.read(clockProvider)();
      unawaited(
        ref
            .read(analyticsProvider)
            .captureStarted(_type, shared: state.origin == CaptureOrigin.share),
      );
    }
  }

  /// Sesi teks baru (tab Buat → Teks, share teks, atau setelah disetujui).
  void reset({String text = '', CaptureOrigin origin = CaptureOrigin.inApp}) =>
      state = CaptureState(
        captureId: newCaptureId(),
        text: text,
        origin: origin,
      );

  /// Sesi foto baru tanpa foto (tab Foto).
  void startPhoto({CaptureOrigin origin = CaptureOrigin.inApp}) =>
      state = CaptureState(
        captureId: newCaptureId(),
        kind: CaptureKind.photo,
        origin: origin,
      );

  /// Sesi suara baru tanpa rekaman (tab Suara).
  void startVoice() =>
      state = CaptureState(captureId: newCaptureId(), kind: CaptureKind.voice);

  /// Foto baru dipilih → captureId baru (path Storage per capture).
  void setPhoto(Uint8List jpeg, String ocrText) => state = CaptureState(
    captureId: newCaptureId(),
    kind: CaptureKind.photo,
    origin: state.origin,
    text: ocrText,
    media: CaptureMedia(
      bytes: jpeg,
      contentType: 'image/jpeg',
      extension: 'jpg',
      deviceText: ocrText,
    ),
    offsets: state.offsets,
    lastQuota: state.lastQuota,
  );

  /// Rekaman baru → captureId baru. Transkrip datang dari server.
  void setVoice(
    Uint8List bytes, {
    required Duration duration,
    String contentType = 'audio/mp4',
    String extension = 'm4a',
  }) => state = CaptureState(
    captureId: newCaptureId(),
    kind: CaptureKind.voice,
    media: CaptureMedia(
      bytes: bytes,
      contentType: contentType,
      extension: extension,
      duration: duration,
    ),
    offsets: state.offsets,
    lastQuota: state.lastQuota,
  );

  void setText(String text) =>
      state = state.copyWith(text: text, clearFailure: true);

  /// Mengirim ke AI. Mengembalikan true bila berhasil (→ Tinjau Hasil).
  Future<bool> analyze() async {
    if (!state.canSubmit) return false;
    _logStart();
    state = state.copyWith(phase: CapturePhase.analyzing, clearFailure: true);
    final repo = ref.read(extractionRepositoryProvider);
    final analytics = ref.read(analyticsProvider);
    final type = _type;
    final now = ref.read(clockProvider)();
    final watch = Stopwatch()..start();
    final s = state;
    try {
      final ExtractionResult result;
      final media = s.media;
      if (s.kind != CaptureKind.text && s.result == null && media != null) {
        var path = media.storagePath;
        if (path == null) {
          final uid = ref.read(currentUidProvider);
          if (uid == null) {
            throw const ExtractionException(ExtractionFailure.unknown);
          }
          try {
            path = await ref
                .read(mediaUploaderProvider)
                .upload(
                  uid: uid,
                  captureId: s.captureId,
                  bytes: media.bytes,
                  extension: media.extension,
                  contentType: media.contentType,
                );
          } on Object catch (e) {
            debugPrint('Unggah media gagal: $e');
            throw const ExtractionException(ExtractionFailure.offline);
          }
          if (!ref.mounted) return false;
          state = state.copyWith(media: media.uploaded(path));
        }
        result = await repo.extractMedia(
          kind: s.kind,
          captureId: s.captureId,
          storagePath: path,
          ocrHint: s.kind == CaptureKind.photo ? s.text.trim() : null,
          now: now,
          origin: s.origin,
        );
      } else {
        result = await repo.extractText(
          captureId: s.captureId,
          text: s.text.trim(),
          now: now,
          origin: s.origin,
          kind: s.kind,
        );
      }
      unawaited(
        analytics.extractionCompleted(
          type,
          proposals: result.proposals.length,
          needsReview: result.proposals.where((p) => p.needsReview).length,
          latencyMs: watch.elapsedMilliseconds,
        ),
      );
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.reviewing,
        result: result,
        // Foto/suara: OCR/transkrip server bisa diedit lalu diekstrak ulang
        // (FR-16).
        text: s.kind != CaptureKind.text && result.sourceText.isNotEmpty
            ? result.sourceText
            : null,
        drafts: [
          for (final p in result.proposals) ProposalDraft.fromProposal(p),
        ],
        lastQuota: result.quota,
      );
      return true;
    } on ExtractionException catch (e) {
      unawaited(analytics.extractionFailed(type, e.failure.name));
      if (e.failure == ExtractionFailure.quotaExceeded) {
        unawaited(analytics.quotaExhausted('free'));
      }
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.failed,
        failure: e.failure,
        lastQuota: e.quota,
      );
      return false;
    } on Object catch (e, st) {
      // Isi pesan pengguna tidak dicatat — hanya jenis error (NFR-24).
      debugPrint('Ekstraksi gagal (tak terduga): $e');
      unawaited(analytics.extractionFailed(type, 'unknown'));
      unawaited(
        ref
            .read(crashReporterProvider)
            .recordError(e, st, reason: 'extraction'),
      );
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.failed,
        failure: ExtractionFailure.unknown,
      );
      return false;
    }
  }

  /// Kembali dari Tinjau Hasil untuk mengubah teks.
  void backToEditing() => state = state.copyWith(phase: CapturePhase.editing);

  void updateDraft(String id, ProposalDraft Function(ProposalDraft) change) {
    state = state.copyWith(
      drafts: [for (final d in state.drafts) d.id == id ? change(d) : d],
    );
  }

  void toggleOffset(int offsetMin) {
    final next = {...state.offsets};
    if (!next.remove(offsetMin)) next.add(offsetMin);
    state = state.copyWith(offsets: next);
  }
}

final captureProvider = NotifierProvider<CaptureController, CaptureState>(
  CaptureController.new,
);

/// Sisa kuota untuk ditampilkan di layar Tangkap. Gagal (offline) → null,
/// tidak menghalangi apa pun.
final quotaProvider = FutureProvider<Quota?>((ref) async {
  try {
    return await ref.read(extractionRepositoryProvider).quota();
  } on Object {
    return null;
  }
});
