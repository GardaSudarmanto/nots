import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/auth/auth_repository.dart';
import 'sign_in_controller.dart';

/// Layar 1 — Selamat Datang (BP Tabel 9).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  static const googleButtonKey = Key('welcome.google');
  static const emulatorButtonKey = Key('welcome.emulator');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(signInControllerProvider, (_, next) {
      final error = next.error;
      if (error is AuthFailure && error.userMessage.isNotEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.userMessage)));
      }
    });

    final isLoading = ref.watch(signInControllerProvider).isLoading;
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
                    FilledButton.icon(
                      key: googleButtonKey,
                      onPressed: isLoading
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
                        key: emulatorButtonKey,
                        onPressed: isLoading
                            ? null
                            : () => ref
                                  .read(signInControllerProvider.notifier)
                                  .signInWithEmulatorTestUser(),
                        child: const Text('Masuk sebagai penguji (emulator)'),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Dengan masuk, kamu menyetujui Syarat & Kebijakan Privasi NOTS.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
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
