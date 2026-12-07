import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/auth/auth_providers.dart';

/// Pengaturan. Sprint 1: profil + keluar.
/// Hapus akun, ekspor data, panduan baterai → Sprint 8.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const signOutKey = Key('settings.signOut');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.ai,
                child: Icon(Icons.person_rounded, color: AppColors.primary),
              ),
              title: Text(user?.displayName ?? 'Tanpa nama'),
              subtitle: Text(user?.email ?? ''),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Card(
            child: ListTile(
              key: signOutKey,
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Keluar'),
              onTap: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ),
        ],
      ),
    );
  }
}
