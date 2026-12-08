import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/nots_ui.dart';
import 'capture_controller.dart';
import 'capture_layout.dart';
import 'capture_text_screen.dart';

/// Catatan privasi di layar share (US-2.4).
class ShareNotice extends StatelessWidget {
  const ShareNotice({super.key});

  static const text = 'NOTS hanya membaca pesan yang kamu bagikan.';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.ai,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.aiOutline),
      ),
      child: const Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.primary),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Dibagikan ke NOTS" untuk teks (US-2.4). Sesi tangkap sudah disiapkan
/// [ShareIntakeHost] (teks + asal share); ekstraksi baru dijalankan saat
/// pengguna menekan "Lanjut ke konfirmasi" — kuota tidak terpotong untuk
/// share yang dibatalkan.
class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen({super.key});

  static const textKey = Key('share.text');
  static const continueKey = Key('share.continue');
  static const cancelKey = Key('share.cancel');

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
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

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(captureProvider.notifier).analyze();
    ref.invalidate(quotaProvider);
    if (!ok || !mounted) return;
    await context.push(Routes.captureReview);
    if (mounted) ref.read(captureProvider.notifier).backToEditing();
  }

  void _cancel() {
    ref.read(captureProvider.notifier).reset();
    context.go(Routes.reminders);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(captureProvider);
    final analyzing = state.phase == CapturePhase.analyzing;

    final theme = Theme.of(context);
    return CaptureScaffold(
      eyebrow: 'Bagikan ke NOTS',
      title: 'Dari grup, jadi ingat.',
      topLabel: 'Bagikan → Konfirmasi',
      busy: analyzing,
      header: const ShareNotice(),
      footnote:
          'AI menyusun usulan pengingat dari pesan ini. Belum menjadi '
          'pengingat sampai kamu mengonfirmasi.',
      cta: analyzing
          ? const AnalyzingIndicator()
          : PrimaryCta(
              buttonKey: ShareScreen.continueKey,
              label: 'Lanjut ke konfirmasi',
              onPressed: state.canSubmit ? _continue : null,
            ),
      secondary: TextButton(
        key: ShareScreen.cancelKey,
        onPressed: analyzing ? null : _cancel,
        child: const Text('Batalkan impor'),
      ),
      children: [
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFDDF3E3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.forum_rounded,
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
                          'Pesan yang dibagikan',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          '${state.length} / $kCaptureMaxChars karakter',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.only(left: AppSpacing.md),
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: AppColors.aiOutline, width: 3),
                  ),
                ),
                child: TextField(
                  key: ShareScreen.textKey,
                  controller: _text,
                  enabled: !analyzing,
                  minLines: 3,
                  maxLines: 12,
                  keyboardType: TextInputType.multiline,
                  style: kSourceTextStyle,
                  decoration: bareInput(
                    error: state.tooLong
                        ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                        : null,
                  ),
                  onChanged: ref.read(captureProvider.notifier).setText,
                ),
              ),
            ],
          ),
        ),
        if (state.phase == CapturePhase.failed && state.failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          CaptureFailureCard(
            failure: state.failure!,
            onRetry: state.failure!.retryable ? _continue : null,
          ),
        ],
      ],
    );
  }
}
