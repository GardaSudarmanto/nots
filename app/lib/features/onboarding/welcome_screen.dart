import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/env/links.dart';
import '../../core/theme/tokens.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/auth/auth_repository.dart';
import 'sign_in_controller.dart';

/// Layar 1 — Selamat Datang (BP Tabel 9).
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  static const googleButtonKey = Key('welcome.google');
  static const emulatorButtonKey = Key('welcome.emulator');
  static const consentKey = Key('welcome.consent');

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  /// Persetujuan eksplisit sebelum masuk (docs/10 §2, UU PDP).
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(signInControllerProvider, (_, next) {
      final error = next.error;
      if (error is AuthFailure && error.userMessage.isNotEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.userMessage)));
      }
    });

    final isLoading = ref.watch(signInControllerProvider).isLoading;
    final canSignIn = _agreed && !isLoading;
    final supportsEmulator = ref
        .watch(authRepositoryProvider)
        .supportsEmulatorSignIn;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        // Bisa di-scroll agar tidak overflow di layar pendek atau ukuran
        // huruf sistem besar (NFR-42), tapi tetap mengisi tinggi layar.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - AppSpacing.xl * 2,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    const _Illustration(),
                    const SizedBox(height: AppSpacing.xxl),
                    Text(
                      'Kuliah jalan.\nTenggat aman.',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Dari pesan, suara, atau foto jadi pengingat. '
                      'Kamu cek dulu, NOTS bantu ingatkan.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const _Steps(),
                    const Spacer(),
                    _ConsentCheckbox(
                      value: _agreed,
                      onChanged: (v) => setState(() => _agreed = v),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton.icon(
                      key: WelcomeScreen.googleButtonKey,
                      onPressed: !canSignIn
                          ? null
                          : () => ref
                                .read(signInControllerProvider.notifier)
                                .signInWithGoogle(),
                      icon: isLoading
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login_rounded),
                      label: const Text('Lanjutkan dengan Google'),
                    ),
                    if (supportsEmulator) ...[
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton(
                        key: WelcomeScreen.emulatorButtonKey,
                        onPressed: !canSignIn
                            ? null
                            : () => ref
                                  .read(signInControllerProvider.notifier)
                                  .signInWithEmulatorTestUser(),
                        child: const Text('Masuk sebagai penguji (emulator)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration();

  @override
  Widget build(BuildContext context) {
    // Placeholder ilustrasi "pesan → pengingat" sampai aset final dari Figma.
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _bubble(Icons.chat_bubble_outline_rounded, AppColors.surface),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
          ),
          _bubble(Icons.alarm_rounded, AppColors.ai),
        ],
      ),
    );
  }

  Widget _bubble(IconData icon, Color bg) => Container(
    width: 88,
    height: 88,
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppColors.outline),
    ),
    child: Icon(icon, size: 40, color: AppColors.primary),
  );
}

class _Steps extends StatelessWidget {
  const _Steps();

  static const _steps = [
    (Icons.edit_note_rounded, 'Tangkap', 'Tulis, ucapkan, atau foto.'),
    (
      Icons.fact_check_outlined,
      'Konfirmasi',
      'AI menemukan tenggat, kamu yang memutuskan.',
    ),
    (
      Icons.notifications_active_outlined,
      'Diingatkan',
      'Pengingat muncul tepat waktu.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (icon, title, desc) in _steps)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$title  ',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextSpan(text: desc),
                      ],
                    ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ConsentCheckbox extends StatefulWidget {
  const _ConsentCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<_ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<_ConsentCheckbox> {
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => _open(SiteLinks.privacy);
  late final _terms = TapGestureRecognizer()
    ..onTap = () => _open(SiteLinks.terms);

  Future<void> _open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  void dispose() {
    _privacy.dispose();
    _terms.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const link = TextStyle(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
    );
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: WelcomeScreen.consentKey,
            value: widget.value,
            onChanged: (v) => widget.onChanged(v ?? false),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => widget.onChanged(!widget.value),
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm + 2),
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'Saya setuju dengan '),
                      TextSpan(text: 'Syarat', style: link, recognizer: _terms),
                      const TextSpan(text: ' dan '),
                      TextSpan(
                        text: 'Kebijakan Privasi',
                        style: link,
                        recognizer: _privacy,
                      ),
                      const TextSpan(
                        text:
                            ' NOTS, termasuk pemrosesan teks/foto/suara '
                            'yang saya kirim oleh penyedia AI.',
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
