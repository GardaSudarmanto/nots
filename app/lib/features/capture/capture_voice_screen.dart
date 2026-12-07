import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/media/voice.dart';
import 'capture_controller.dart';
import 'capture_mode.dart';
import 'capture_text_screen.dart';

enum _Mic { idle, recording, denied, deniedForever }

/// Layar 3 — Tangkap: Suara (US-2.2). Rekam ≤ 2 menit → unggah → AI
/// mentranskrip sekaligus mengekstrak (ADR-04) → transkrip bisa diedit →
/// Tinjau hasil ekstraksi.
class CaptureVoiceScreen extends ConsumerStatefulWidget {
  const CaptureVoiceScreen({super.key});

  static const recordKey = Key('voice.record');
  static const stopKey = Key('voice.stop');
  static const cancelKey = Key('voice.cancel');
  static const timerKey = Key('voice.timer');
  static const transcriptKey = Key('voice.transcript');
  static const reviewKey = Key('voice.review');
  static const rerecordKey = Key('voice.rerecord');
  static const settingsKey = Key('voice.settings');
  static const useTextKey = Key('voice.useText');
  static const manualKey = Key('voice.manual');

  static const deniedMessage =
      'Izin mikrofon ditolak. Aktifkan di pengaturan untuk merekam, '
      'atau pakai Teks.';
  static const emptyTranscript =
      'Suara tidak terdengar jelas. Rekam ulang atau ketik manual di sini.';

  @override
  ConsumerState<CaptureVoiceScreen> createState() => _CaptureVoiceScreenState();
}

class _CaptureVoiceScreenState extends ConsumerState<CaptureVoiceScreen> {
  static const _tick = Duration(milliseconds: 100);
  static const _bars = 48;

  late final TextEditingController _text;
  _Mic _mic = _Mic.idle;
  Duration _elapsed = Duration.zero;
  final List<double> _levels = [];
  Timer? _timer;
  StreamSubscription<double>? _levelSub;
  bool _stopping = false;

  /// Disimpan di initState: `ref` tidak boleh dipakai di dispose.
  late final VoiceRecorder _recorder;

  @override
  void initState() {
    super.initState();
    _recorder = ref.read(voiceRecorderProvider);
    _text = TextEditingController(text: ref.read(captureProvider).text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_levelSub?.cancel());
    if (_mic == _Mic.recording) unawaited(_recorder.cancel());
    _text.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final permission = await _recorder.requestPermission();
    if (!mounted) return;
    if (permission != MicPermission.granted) {
      setState(
        () => _mic = permission == MicPermission.permanentlyDenied
            ? _Mic.deniedForever
            : _Mic.denied,
      );
      return;
    }
    try {
      await _recorder.start();
    } on Object {
      _snack('Mikrofon tidak bisa dipakai. Coba lagi.');
      return;
    }
    if (!mounted) return;
    ref.read(captureProvider.notifier).startVoice();
    _text.clear();
    _levels.clear();
    _elapsed = Duration.zero;
    _levelSub = _recorder.levels.listen((l) {
      if (!mounted) return;
      setState(() {
        _levels.add(l);
        if (_levels.length > _bars) _levels.removeAt(0);
      });
    });
    _timer = Timer.periodic(_tick, (_) {
      if (!mounted) return;
      setState(() => _elapsed += _tick);
      if (_elapsed >= kMaxRecording) unawaited(_stop());
    });
    setState(() => _mic = _Mic.recording);
  }

  Future<void> _stop() async {
    if (_stopping || _mic != _Mic.recording) return;
    _stopping = true;
    _stopLevels();
    RecordedAudio? audio;
    try {
      audio = await _recorder.stop();
    } on Object {
      audio = null;
    }
    _stopping = false;
    if (!mounted) return;
    setState(() => _mic = _Mic.idle);
    if (audio == null || audio.bytes.isEmpty) {
      _snack('Rekaman gagal. Coba lagi.');
      return;
    }
    ref
        .read(captureProvider.notifier)
        .setVoice(
          audio.bytes,
          duration: _elapsed,
          contentType: audio.contentType,
          extension: audio.extension,
        );
    await _transcribe();
  }

  void _stopLevels() {
    _timer?.cancel();
    _timer = null;
    // Tidak ditunggu: penghentian stream level tidak boleh menahan rekaman.
    unawaited(_levelSub?.cancel());
    _levelSub = null;
  }

  Future<void> _cancelRecording() async {
    _stopLevels();
    await _recorder.cancel();
    if (!mounted) return;
    setState(() {
      _mic = _Mic.idle;
      _elapsed = Duration.zero;
      _levels.clear();
    });
  }

  /// Unggah + transkrip (memotong 1 kuota bila berhasil).
  Future<void> _transcribe() async {
    await ref.read(captureProvider.notifier).analyze();
    ref.invalidate(quotaProvider);
    if (mounted) _text.text = ref.read(captureProvider).text;
  }

  Future<void> _review() async {
    FocusScope.of(context).unfocus();
    final capture = ref.read(captureProvider.notifier);
    if (!ref.read(captureProvider).resultIsCurrent) {
      // Transkrip diedit → ekstrak ulang dari teks (gratis ≤ 10 menit).
      final ok = await capture.analyze();
      ref.invalidate(quotaProvider);
      if (!ok || !mounted) return;
    }
    await context.push(Routes.captureReview);
    if (!mounted) return;
    capture.backToEditing();
    _text.text = ref.read(captureProvider).text;
  }

  Future<void> _retry() async {
    // Gagal sebelum ada transkrip → ulangi unggah/transkrip; sesudahnya →
    // ekstrak ulang dari teks.
    if (ref.read(captureProvider).result == null) {
      await _transcribe();
    } else {
      await _review();
    }
  }

  void _useText() {
    ref.read(captureProvider.notifier).reset();
    context.pushReplacement(Routes.captureText);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(captureProvider);
    final theme = Theme.of(context);
    final analyzing = state.phase == CapturePhase.analyzing;
    final recording = _mic == _Mic.recording;
    final busy = analyzing || recording || _stopping;
    final recorded = state.media;
    final quota = state.lastQuota ?? ref.watch(quotaProvider).value;
    final canReview =
        !busy &&
        (state.resultIsCurrent
            ? state.text.trim().isNotEmpty
            : state.result != null && state.canSubmit);

    return Scaffold(
      appBar: AppBar(title: const Text('Tangkap tugas')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CaptureModeSegments(current: CaptureKind.voice, enabled: !busy),
              const SizedBox(height: AppSpacing.xl),
              if (_mic == _Mic.denied || _mic == _Mic.deniedForever)
                _PermissionDenied(
                  forever: _mic == _Mic.deniedForever,
                  onRetry: _record,
                  onSettings: _recorder.openSettings,
                  onUseText: _useText,
                )
              else if (recording || _stopping)
                _Recording(
                  elapsed: _elapsed,
                  levels: _levels,
                  bars: _bars,
                  onStop: _stop,
                  onCancel: _cancelRecording,
                )
              else if (recorded == null)
                _Idle(onRecord: _record)
              else ...[
                Row(
                  children: [
                    const Icon(Icons.graphic_eq_rounded),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Rekaman ${formatClock(recorded.duration ?? Duration.zero)}',
                      style: theme.textTheme.titleSmall,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      key: CaptureVoiceScreen.rerecordKey,
                      onPressed: busy ? null : _record,
                      icon: const Icon(Icons.mic_rounded),
                      label: const Text('Rekam ulang'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (state.result != null) ...[
                  if (state.result!.sourceText.trim().isEmpty &&
                      state.text.trim().isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.md),
                      child: CaptureHint(
                        icon: Icons.hearing_disabled_outlined,
                        text: CaptureVoiceScreen.emptyTranscript,
                      ),
                    ),
                  TextField(
                    key: CaptureVoiceScreen.transcriptKey,
                    controller: _text,
                    enabled: !busy,
                    minLines: 4,
                    maxLines: 10,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      labelText: 'Transkrip',
                      alignLabelWithHint: true,
                      helperText: 'Perbaiki bila ada yang salah dengar.',
                      errorText: state.tooLong
                          ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                          : null,
                    ),
                    onChanged: ref.read(captureProvider.notifier).setText,
                  ),
                ],
              ],
              if (quota != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Sisa AI: ${quota.remaining}/${quota.limit} bulan ini',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              const CaptureHint(
                icon: Icons.verified_user_outlined,
                text: 'Rekaman dihapus otomatis setelah 30 hari. Belum jadi pengingat sebelum kamu setujui.',
              ),
              if (state.phase == CapturePhase.failed &&
                  state.failure != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CaptureFailureCard(
                  failure: state.failure!,
                  onRetry: state.failure!.retryable ? _retry : null,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (analyzing)
                AnalyzingIndicator(
                  label: state.result == null
                      ? 'Mentranskrip…'
                      : 'AI menganalisis…',
                )
              else if (recorded != null)
                FilledButton.icon(
                  key: CaptureVoiceScreen.reviewKey,
                  onPressed: canReview ? _review : null,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Tinjau hasil ekstraksi'),
                ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                key: CaptureVoiceScreen.manualKey,
                onPressed: busy ? null : () => context.push(Routes.newTask),
                child: const Text('Isi manual saja'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 0:42 — menit tanpa nol di depan.
String formatClock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

class _Idle extends StatelessWidget {
  const _Idle({required this.onRecord});

  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox.square(
          dimension: 96,
          child: FilledButton(
            key: CaptureVoiceScreen.recordKey,
            onPressed: onRecord,
            style: FilledButton.styleFrom(shape: const CircleBorder()),
            child: const Icon(
              Icons.mic_rounded,
              size: 40,
              semanticLabel: 'Mulai merekam',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Tekan untuk merekam. Maksimal ${kMaxRecording.inMinutes} menit.',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Contoh: "kuis Fisika Dasar sabtu jam 8 pagi"',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Recording extends StatelessWidget {
  const _Recording({
    required this.elapsed,
    required this.levels,
    required this.bars,
    required this.onStop,
    required this.onCancel,
  });

  final Duration elapsed;
  final List<double> levels;
  final int bars;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Gelombang suara',
          child: SizedBox(
            height: 72,
            child: CustomPaint(
              painter: _WavePainter(
                levels: levels,
                bars: bars,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          '${formatClock(elapsed)} / ${formatClock(kMaxRecording)}',
          key: CaptureVoiceScreen.timerKey,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              key: CaptureVoiceScreen.cancelKey,
              onPressed: onCancel,
              child: const Text('Batal'),
            ),
            const SizedBox(width: AppSpacing.lg),
            FilledButton.icon(
              key: CaptureVoiceScreen.stopKey,
              onPressed: onStop,
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Berhenti'),
            ),
          ],
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.levels, required this.bars, required this.color});

  final List<double> levels;
  final int bars;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    final step = size.width / bars;
    paint.strokeWidth = math.max(2, step * 0.5);
    final mid = size.height / 2;
    final offset = bars - levels.length;
    for (var i = 0; i < bars; i++) {
      final level = i < offset ? 0.0 : levels[i - offset];
      final h = math.max(2, level * size.height * 0.9) / 2;
      final x = step * i + step / 2;
      canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}

class _PermissionDenied extends StatelessWidget {
  const _PermissionDenied({
    required this.forever,
    required this.onRetry,
    required this.onSettings,
    required this.onUseText,
  });

  final bool forever;
  final VoidCallback onRetry;
  final Future<void> Function() onSettings;
  final VoidCallback onUseText;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CaptureHint(
              icon: Icons.mic_off_rounded,
              text: CaptureVoiceScreen.deniedMessage,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  key: CaptureVoiceScreen.useTextKey,
                  onPressed: onUseText,
                  child: const Text('Pakai Teks'),
                ),
                if (forever)
                  FilledButton(
                    key: CaptureVoiceScreen.settingsKey,
                    onPressed: () => unawaited(onSettings()),
                    child: const Text('Buka pengaturan'),
                  )
                else
                  FilledButton(
                    key: CaptureVoiceScreen.recordKey,
                    onPressed: onRetry,
                    child: const Text('Izinkan mikrofon'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
