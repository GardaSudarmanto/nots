import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/notifications/notification_providers.dart';

/// Pengaturan. Sprint 3: profil, status notifikasi + uji, keluar.
/// Hapus akun, ekspor data, panduan baterai → Sprint 8.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const signOutKey = Key('settings.signOut');
  static const testNowKey = Key('settings.testNow');
  static const testLaterKey = Key('settings.testLater');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final status = ref.watch(notificationStatusProvider).value;
    final gateway = ref.read(notificationGatewayProvider);
    final theme = Theme.of(context);

    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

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
          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xs),
            child: Text('Notifikasi', style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    status?.enabled ?? false
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                  ),
                  title: const Text('Izin notifikasi'),
                  subtitle: Text(
                    status == null
                        ? 'Memeriksa…'
                        : status.enabled
                        ? 'Aktif'
                        : 'Mati — pengingat tidak akan muncul',
                  ),
                  trailing: status != null && !status.enabled
                      ? TextButton(
                          onPressed: () async {
                            if (!await gateway.requestPermission()) {
                              await gateway.openSettings();
                            }
                            ref.invalidate(notificationStatusProvider);
                          },
                          child: const Text('Nyalakan'),
                        )
                      : null,
                ),
                ListTile(
                  leading: const Icon(Icons.alarm_rounded),
                  title: const Text('Pengingat tepat waktu'),
                  subtitle: Text(
                    status == null
                        ? 'Memeriksa…'
                        : status.exactAlarmsAllowed
                        ? 'Aktif'
                        : 'Belum diizinkan — bisa telat beberapa menit',
                  ),
                  trailing: status != null && !status.exactAlarmsAllowed
                      ? TextButton(
                          onPressed: () async {
                            await gateway.requestExactAlarms();
                            ref.invalidate(notificationStatusProvider);
                          },
                          child: const Text('Izinkan'),
                        )
                      : null,
                ),
                ListTile(
                  key: testNowKey,
                  leading: const Icon(Icons.notifications_none_rounded),
                  title: const Text('Kirim notifikasi uji'),
                  subtitle: const Text(
                    'Cek apakah notifikasi muncul di HP ini',
                  ),
                  onTap: () async {
                    await gateway.showTest();
                    toast('Notifikasi uji dikirim.');
                  },
                ),
                ListTile(
                  key: testLaterKey,
                  leading: const Icon(Icons.timer_outlined),
                  title: const Text('Uji pengingat 2 menit lagi'),
                  subtitle: const Text(
                    'Tutup app atau kunci layar, lalu lihat apakah muncul tepat waktu',
                  ),
                  onTap: () async {
                    await gateway.scheduleTest(const Duration(minutes: 2));
                    toast('Uji pengingat dijadwalkan 2 menit lagi.');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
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
