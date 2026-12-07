import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../domain/extraction.dart';
import '../capture/capture_controller.dart';

/// Tab Buat: Teks, Suara, Foto (AI) + manual. Sisa kuota terlihat di sini
/// (US-6.1); jalur manual selalu tersedia, juga saat AI gagal / kuota habis
/// (US-2.5).
class CreateScreen extends ConsumerWidget {
  const CreateScreen({super.key});

  static const manualKey = Key('create.manual');
  static const photoKey = Key('create.photo');
  static const textKey = Key('create.text');
  static const voiceKey = Key('create.voice');
  static const quotaKey = Key('create.quota');
  static const quotaOutKey = Key('create.quotaOut');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Kuota terbaru: dari ekstraksi terakhir, atau dibaca dari server.
    final quota =
        ref.watch(captureProvider.select((s) => s.lastQuota)) ??
        ref.watch(quotaProvider).value;
    final out = quota != null && quota.remaining == 0;
    void open(String route, void Function(CaptureController) start) {
      start(ref.read(captureProvider.notifier));
      context.push(route);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Buat pengingat')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(quotaProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              'Tangkap tugas dari mana saja. AI mencari tenggatnya, kamu yang '
              'memutuskan.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (out)
              _QuotaOut(quota: quota)
            else if (quota != null)
              Row(
                key: quotaKey,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'Sisa ${quota.remaining} dari ${quota.limit} bulan ini',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.lg),
            _Option(
              key: textKey,
              icon: Icons.content_paste_rounded,
              title: 'Teks',
              subtitle: 'Tempel pesan dari grup atau LMS',
              disabledReason: out ? 'kuota habis' : null,
              onTap: () => open(Routes.captureText, (c) => c.reset()),
            ),
            _Option(
              key: voiceKey,
              icon: Icons.mic_none_rounded,
              title: 'Suara',
              subtitle: 'Rekam, AI menuliskannya',
              disabledReason: out ? 'kuota habis' : null,
              onTap: () => open(Routes.captureVoice, (c) => c.startVoice()),
            ),
            _Option(
              key: photoKey,
              icon: Icons.photo_camera_outlined,
              title: 'Foto',
              subtitle: 'Potret pengumuman atau papan tulis',
              disabledReason: out ? 'kuota habis' : null,
              onTap: () => open(Routes.capturePhoto, (c) => c.startPhoto()),
            ),
            _Option(
              key: manualKey,
              icon: Icons.edit_outlined,
              title: 'Tulis manual',
              subtitle: 'Isi judul dan tenggat sendiri',
              onTap: () => context.push(Routes.newTask),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kuota habis (US-6.1): AI dimatikan dengan pesan ramah + jalur manual.
/// Tawaran Pro menyusul setelah Pro aktif (S12).
class _QuotaOut extends StatelessWidget {
  const _QuotaOut({required this.quota});

  final Quota quota;

  @override
  Widget build(BuildContext context) {
    final reset = DateFormat(
      'd MMMM',
      'id_ID',
    ).format(quota.resetsAt.toLocal());
    return Card(
      key: CreateScreen.quotaOutKey,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.warning),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.hourglass_bottom_rounded,
              color: AppColors.warning,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Kuota AI bulan ini (${quota.limit}x) sudah terpakai semua. '
                'Kembali penuh $reset. Sementara itu, kamu tetap bisa menulis '
                'pengingat manual.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.disabledReason,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  /// Diisi bila opsi tidak bisa dipakai (mis. kuota habis).
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: ListTile(
          enabled: disabledReason == null,
          minVerticalPadding: AppSpacing.md,
          leading: CircleAvatar(
            backgroundColor: AppColors.ai,
            child: Icon(icon, color: AppColors.primary),
          ),
          title: Text(title),
          subtitle: Text(
            disabledReason == null ? subtitle : '$subtitle · $disabledReason',
          ),
          trailing: disabledReason == null
              ? const Icon(Icons.chevron_right_rounded)
              : null,
          onTap: onTap,
        ),
      ),
    );
  }
}
