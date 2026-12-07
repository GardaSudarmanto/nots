import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/clock.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../domain/extraction.dart';
import '../../domain/review_logic.dart';
import '../../domain/task_logic.dart';

/// Batas teks (docs/07; server memvalidasi ulang).
const kCaptureMinChars = 5;
const kCaptureMaxChars = 5000;

enum CapturePhase { editing, analyzing, failed, reviewing }

/// Satu sesi Tangkap → Konfirmasi. Hidup lintas layar Tangkap Teks & Tinjau
/// Hasil; dimulai ulang tiap kali pengguna membuka Tangkap Teks dari tab Buat.
class CaptureState {
  const CaptureState({
    required this.captureId,
    this.text = '',
    this.phase = CapturePhase.editing,
    this.failure,
    this.result,
    this.drafts = const [],
    this.offsets = const {...kDefaultReminderOffsets},
    this.lastQuota,
  });

  /// Tetap sama selama sesi → edit teks lalu ekstrak ulang = re-extract
  /// gratis ≤ 10 menit (FR-16).
  final String captureId;
  final String text;
  final CapturePhase phase;
  final ExtractionFailure? failure;
  final ExtractionResult? result;
  final List<ProposalDraft> drafts;

  /// Pilihan pengingat untuk semua usulan (US-3.2).
  final Set<int> offsets;
  final Quota? lastQuota;

  int get length => text.trim().length;
  bool get tooLong => length > kCaptureMaxChars;
  bool get canSubmit =>
      length >= kCaptureMinChars && !tooLong && phase != CapturePhase.analyzing;

  CaptureState copyWith({
    String? text,
    CapturePhase? phase,
    ExtractionFailure? failure,
    bool clearFailure = false,
    ExtractionResult? result,
    List<ProposalDraft>? drafts,
    Set<int>? offsets,
    Quota? lastQuota,
  }) => CaptureState(
    captureId: captureId,
    text: text ?? this.text,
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

  /// Sesi baru (tab Buat → Teks, atau setelah disetujui).
  void reset({String text = ''}) =>
      state = CaptureState(captureId: newCaptureId(), text: text);

  void setText(String text) =>
      state = state.copyWith(text: text, clearFailure: true);

  /// Mengirim teks ke AI. Mengembalikan true bila berhasil (→ Tinjau Hasil).
  Future<bool> analyze() async {
    if (!state.canSubmit) return false;
    state = state.copyWith(phase: CapturePhase.analyzing, clearFailure: true);
    try {
      final result = await ref
          .read(extractionRepositoryProvider)
          .extractText(
            captureId: state.captureId,
            text: state.text.trim(),
            now: ref.read(clockProvider)(),
          );
      if (!ref.mounted) return false;
      state = state.copyWith(
        phase: CapturePhase.reviewing,
        result: result,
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
