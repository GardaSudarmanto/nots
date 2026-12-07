import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../capture/capture_controller.dart';

/// Tab Buat. Sprint 5: Teks (AI) aktif; suara/foto menyusul (Sprint 6–7).
/// Jalur manual selalu tersedia, juga saat AI gagal (US-2.5).
class CreateScreen extends ConsumerWidget {
  const CreateScreen({super.key});

  static const manualKey = Key('create.manual');
  static const photoKey = Key('create.photo');
  static const textKey = Key('create.text');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Buat pengingat')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            'Tangkap tugas dari mana saja. AI mencari tenggatnya, kamu yang '
            'memutuskan.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          _Option(
            key: textKey,
            icon: Icons.content_paste_rounded,
            title: 'Teks',
            subtitle: 'Tempel pesan dari grup atau LMS',
            onTap: () {
              ref.read(captureProvider.notifier).reset();
              context.push(Routes.captureText);
            },
          ),
          const _Option(
            icon: Icons.mic_none_rounded,
            title: 'Suara',
            subtitle: 'Rekam, AI menuliskannya',
            comingSoon: true,
          ),
          _Option(
            key: photoKey,
            icon: Icons.photo_camera_outlined,
            title: 'Foto',
            subtitle: 'Potret pengumuman atau papan tulis',
            onTap: () {
              ref.read(captureProvider.notifier).startPhoto();
              context.push(Routes.capturePhoto);
            },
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
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.comingSoon = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool comingSoon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: ListTile(
          enabled: !comingSoon,
          minVerticalPadding: AppSpacing.md,
          leading: CircleAvatar(
            backgroundColor: AppColors.ai,
            child: Icon(icon, color: AppColors.primary),
          ),
          title: Text(title),
          subtitle: Text(comingSoon ? '$subtitle · segera hadir' : subtitle),
          trailing: comingSoon ? null : const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      ),
    );
  }
}
