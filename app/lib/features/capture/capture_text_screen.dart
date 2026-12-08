import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/nots_ui.dart';
import '../../domain/extraction.dart';
import '../../data/extraction/extraction_repository.dart';
import 'capture_controller.dart';
import 'capture_layout.dart';
import 'capture_mode.dart';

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

    return CaptureScaffold(
      title: 'Ada tugas apa?',
      subtitle: 'Tempel atau ketik pesan tugas. AI akan merapikannya.',
      busy: analyzing,
      header: CaptureModeSegments(
        current: CaptureKind.text,
        enabled: !analyzing,
      ),
      cta: analyzing
          ? const AnalyzingIndicator()
          : PrimaryCta(
              buttonKey: CaptureTextScreen.submitKey,
              label: 'Ekstrak & tinjau',
              onPressed: state.canSubmit ? _submit : null,
            ),
      secondary: TextButton(
        key: CaptureTextScreen.manualKey,
        onPressed: analyzing ? null : () => context.push(Routes.newTask),
        child: const Text('Isi manual saja'),
      ),
      children: [
        AiSourceCard(
          label: 'Teks sumber',
          trailing: TextButton.icon(
            key: CaptureTextScreen.pasteKey,
            onPressed: analyzing ? null : _paste,
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: const Text('Tempel'),
          ),
          child: TextField(
            key: CaptureTextScreen.textKey,
            controller: _text,
            enabled: !analyzing,
            minLines: 5,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
            style: kSourceTextStyle,
            decoration: bareInput(
              hint: 'Tempel pesan dari grup kelas, LMS, atau pengumuman…',
              error: state.tooLong
                  ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                  : null,
            ),
            onChanged: ref.read(captureProvider.notifier).setText,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        CaptureMeta(
          left: '${state.length} / $kCaptureMaxChars karakter',
          right: quota == null
              ? null
              : 'Sisa AI: ${quota.remaining}/${quota.limit} bulan ini',
        ),
        if (state.phase == CapturePhase.failed && state.failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          CaptureFailureCard(
            failure: state.failure!,
            onRetry: state.failure!.retryable ? _submit : null,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SoftCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFDDF3E3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_rounded,
                  size: 20,
                  color: Color(0xFF1E7A45),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tugasnya ada di WhatsApp?',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pilih pesan → Bagikan → NOTS. Bisa juga dari foto '
                      'di galeri.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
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
  const AnalyzingIndicator({this.label = 'AI menganalisis…', super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.ai,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.aiOutline),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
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
        side: BorderSide(color: color.withValues(alpha: 0.5)),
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
