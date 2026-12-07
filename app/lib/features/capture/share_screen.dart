import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import 'capture_controller.dart';
import 'capture_text_screen.dart';

/// Catatan privasi di layar share (US-2.4).
class ShareNotice extends StatelessWidget {
  const ShareNotice({super.key});

  static const text = 'NOTS hanya membaca pesan yang kamu bagikan.';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.ai,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: const CaptureHint(icon: Icons.lock_outline_rounded, text: text),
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

    return Scaffold(
      appBar: AppBar(title: const Text('Dibagikan ke NOTS')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ShareNotice(),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                key: ShareScreen.textKey,
                controller: _text,
                enabled: !analyzing,
                minLines: 4,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: 'Pesan yang dibagikan',
                  alignLabelWithHint: true,
                  errorText: state.tooLong
                      ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                      : null,
                  helperText: '${state.length} / $kCaptureMaxChars',
                ),
                onChanged: ref.read(captureProvider.notifier).setText,
              ),
              const SizedBox(height: AppSpacing.sm),
              const CaptureHint(
                icon: Icons.verified_user_outlined,
                text: 'Belum jadi pengingat sebelum kamu cek & setujui di langkah berikutnya.',
              ),
              if (state.phase == CapturePhase.failed &&
                  state.failure != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CaptureFailureCard(
                  failure: state.failure!,
                  onRetry: state.failure!.retryable ? _continue : null,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (analyzing)
                const AnalyzingIndicator()
              else
                FilledButton.icon(
                  key: ShareScreen.continueKey,
                  onPressed: state.canSubmit ? _continue : null,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Lanjut ke konfirmasi'),
                ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                key: ShareScreen.cancelKey,
                onPressed: analyzing ? null : _cancel,
                child: const Text('Batalkan impor'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
