import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../domain/extraction.dart';
import 'capture_controller.dart';

/// Layar 3 — Tangkap: Teks (US-2.1).
class CaptureTextScreen extends ConsumerStatefulWidget {
  const CaptureTextScreen({super.key});

  static const textKey = Key('capture.text');
  static const submitKey = Key('capture.submit');
  static const pasteKey = Key('capture.paste');
  static const manualKey = Key('capture.manual');
  static const retryKey = Key('capture.retry');

  @override
  ConsumerState<CaptureTextScreen> createState() => _CaptureTextScreenState();
}

class _CaptureTextScreenState extends ConsumerState<CaptureTextScreen> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: ref.read(captureProvider).text);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text;
    if (pasted == null || pasted.isEmpty || !mounted) return;
    _text.text = pasted;
    ref.read(captureProvider.notifier).setText(pasted);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(captureProvider.notifier).analyze();
    ref.invalidate(quotaProvider);
    if (!ok || !mounted) return;
    await context.push(Routes.captureReview);
    // Kembali dari Tinjau Hasil (bukan setelah disetujui) → teks bisa diedit
    // dan diekstrak ulang dengan captureId yang sama.
    if (mounted) ref.read(captureProvider.notifier).backToEditing();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(captureProvider);
    final theme = Theme.of(context);
    final analyzing = state.phase == CapturePhase.analyzing;
    final quota = state.lastQuota ?? ref.watch(quotaProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Tangkap tugas')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    icon: Icon(Icons.content_paste_rounded),
                    label: Text('Teks'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: Icon(Icons.mic_none_rounded),
                    label: Text('Suara'),
                    enabled: false,
                  ),
                  ButtonSegment(
                    value: 2,
                    icon: Icon(Icons.photo_camera_outlined),
                    label: Text('Foto'),
                  ),
                ],
                selected: const {0},
                showSelectedIcon: false,
                onSelectionChanged: analyzing
                    ? null
                    : (s) {
                        if (s.first != 2) return;
                        ref.read(captureProvider.notifier).startPhoto();
                        context.pushReplacement(Routes.capturePhoto);
                      },
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                key: CaptureTextScreen.textKey,
                controller: _text,
                enabled: !analyzing,
                minLines: 6,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText:
                      'Tempel pesan dari grup kelas, LMS, atau pengumuman…',
                  alignLabelWithHint: true,
                  errorText: state.tooLong
                      ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                      : null,
                  helperText: '${state.length} / $kCaptureMaxChars',
                ),
                onChanged: ref.read(captureProvider.notifier).setText,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  TextButton.icon(
                    key: CaptureTextScreen.pasteKey,
                    onPressed: analyzing ? null : _paste,
                    icon: const Icon(Icons.content_paste_go_rounded),
                    label: const Text('Tempel'),
                  ),
                  const Spacer(),
                  if (quota != null)
                    Text(
                      'Sisa AI: ${quota.remaining}/${quota.limit} bulan ini',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              CaptureHint(
                icon: Icons.tips_and_updates_outlined,
                text: 'Di WhatsApp: tekan lama pesan → Salin, lalu tekan Tempel di sini.',
              ),
              const SizedBox(height: AppSpacing.xs),
              CaptureHint(
                icon: Icons.verified_user_outlined,
                text: 'Belum jadi pengingat sebelum kamu cek & setujui di langkah berikutnya.',
              ),
              if (state.phase == CapturePhase.failed &&
                  state.failure != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CaptureFailureCard(
                  failure: state.failure!,
                  onRetry: state.failure!.retryable ? _submit : null,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (analyzing)
                const AnalyzingIndicator()
              else
                FilledButton.icon(
                  key: CaptureTextScreen.submitKey,
                  onPressed: state.canSubmit ? _submit : null,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Ekstrak dan tinjau'),
                ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                key: CaptureTextScreen.manualKey,
                onPressed: analyzing
                    ? null
                    : () => context.push(Routes.newTask),
                child: const Text('Isi manual saja'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CaptureHint extends StatelessWidget {
  const CaptureHint({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

class AnalyzingIndicator extends StatelessWidget {
  const AnalyzingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.ai,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: AppSpacing.md),
            Text('AI menganalisis…'),
          ],
        ),
      ),
    );
  }
}

class CaptureFailureCard extends StatelessWidget {
  const CaptureFailureCard({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final ExtractionFailure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final color = failure == ExtractionFailure.quotaExceeded
        ? AppColors.warning
        : AppColors.danger;
    return Card(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: color),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: color),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                failure.message,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
            if (onRetry != null)
              TextButton(
                key: CaptureTextScreen.retryKey,
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
          ],
        ),
      ),
    );
  }
}
