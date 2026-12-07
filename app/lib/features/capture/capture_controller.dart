import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/clock.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/media/media.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/extraction.dart';
import '../../domain/review_logic.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';

/// Batas teks (docs/07; server memvalidasi ulang).
const kCaptureMinChars = 5;
const kCaptureMaxChars = 5000;

enum CapturePhase { editing, analyzing, failed, reviewing }

/// Foto yang sedang ditangkap (US-2.3).
class CapturePhoto {
  const CapturePhoto({
    required this.jpeg,
    required this.ocrText,
    this.storagePath,
  });

  /// Sudah dikompres (≤ 1.600 px).
  final Uint8List jpeg;

  /// Hasil OCR perangkat saat foto dipilih (sebelum diedit).
  final String ocrText;

  /// Terisi setelah diunggah — tidak diunggah ulang saat "Coba lagi".
  final String? storagePath;

  CapturePhoto uploaded(String path) =>
      CapturePhoto(jpeg: jpeg, ocrText: ocrText, storagePath: path);
}

/// Satu sesi Tangkap → Konfirmasi. Hidup lintas layar Tangkap & Tinjau
/// Hasil; dimulai ulang dari tab Buat, dari share, dan setelah disetujui.
class CaptureState {
  const CaptureState({
    required this.captureId,
    this.kind = CaptureKind.text,
    this.origin = CaptureOrigin.inApp,
    this.text = '',
    this.photo,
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

  /// Teks tempel/share, atau teks terdeteksi dari foto (bisa diedit).
  final String text;
  final CapturePhoto? photo;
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
    // Foto: server membaca gambarnya sendiri, teks pratinjau boleh kosong.
    if (kind == CaptureKind.photo && result == null) return photo != null;
    return length >= kCaptureMinChars;
  }

  /// Sumber tugas yang disimpan (dok 05).
  TaskSource get taskSource => switch ((kind, origin)) {
    (CaptureKind.text, CaptureOrigin.inApp) => TaskSource.text,
    (CaptureKind.text, CaptureOrigin.share) => TaskSource.shareText,
    (CaptureKind.photo, CaptureOrigin.inApp) => TaskSource.photo,
    (CaptureKind.photo, CaptureOrigin.share) => TaskSource.shareImage,
  };

  CaptureState copyWith({
    String? text,
    CapturePhoto? photo,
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
    photo: photo ?? this.photo,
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

  /// Foto baru dipilih → captureId baru (path Storage per capture).
  void setPhoto(Uint8List jpeg, String ocrText) => state = CaptureState(
    captureId: newCaptureId(),
    kind: CaptureKind.photo,
    origin: state.origin,
    text: ocrText,
    photo: CapturePhoto(jpeg: jpeg, ocrText: ocrText),
    offsets: state.offsets,
    lastQuota: state.lastQuota,
  );

  void setText(String text) =>
      state = state.copyWith(text: text, clearFailure: true);

  /// Mengirim ke AI. Mengembalikan true bila berhasil (→ Tinjau Hasil).
  Future<bool> analyze() async {
    if (!state.canSubmit) return false;
    state = state.copyWith(phase: CapturePhase.analyzing, clearFailure: true);
    final repo = ref.read(extractionRepositoryProvider);
    final now = ref.read(clockProvider)();
    final s = state;
    try {
      final ExtractionResult result;
      final photo = s.photo;
      if (s.kind == CaptureKind.photo && s.result == null && photo != null) {
        var path = photo.storagePath;
        if (path == null) {
          final uid = ref.read(currentUidProvider);
          if (uid == null) {
            throw const ExtractionException(ExtractionFailure.unknown);
          }
          try {
            path = await ref
                .read(mediaUploaderProvider)
                .uploadCaptureImage(
                  uid: uid,
                  captureId: s.captureId,
                  jpeg: photo.jpeg,
                );
          } on Object {
            throw const ExtractionException(ExtractionFailure.offline);
          }
          if (!ref.mounted) return false;
          state = state.copyWith(photo: photo.uploaded(path));
        }
        result = await repo.extractPhoto(
          captureId: s.captureId,
          storagePath: path,
          ocrHint: s.text.trim(),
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
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.reviewing,
        result: result,
        // Foto: teks hasil OCR server bisa diedit lalu diekstrak ulang (FR-16).
        text: s.kind == CaptureKind.photo && result.sourceText.isNotEmpty
            ? result.sourceText
            : null,
        drafts: [
          for (final p in result.proposals) ProposalDraft.fromProposal(p),
        ],
        lastQuota: result.quota,
      );
      return true;
    } on ExtractionException catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.failed,
        failure: e.failure,
        lastQuota: e.quota,
      );
      return false;
    } on Object {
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
