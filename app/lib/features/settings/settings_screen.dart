import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/env/links.dart';
import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../data/account/account_repository.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/device/battery.dart';
import '../../data/notifications/notification_providers.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/battery_tips.dart';
import 'delete_account_dialogs.dart';
import 'settings_controllers.dart';

/// Pengaturan: profil, notifikasi & baterai (US-1.3), privasi & data
/// (FR-44, UU PDP), akun (US-1.4).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const signOutKey = Key('settings.signOut');
  static const testNowKey = Key('settings.testNow');
  static const testLaterKey = Key('settings.testLater');
  static const batteryKey = Key('settings.battery');
  static const telemetryKey = Key('settings.telemetry');
  static const aiImprovementKey = Key('settings.aiImprovement');
  static const exportKey = Key('settings.export');
  static const deleteKey = Key('settings.delete');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final status = ref.watch(notificationStatusProvider).value;
    final gateway = ref.read(notificationGatewayProvider);
    final battery = ref.watch(batteryStatusProvider).value;
    final telemetry = ref.watch(telemetryProvider);
    final consents = ref.watch(consentsProvider).value;
    final op = ref.watch(accountOpsProvider);
    final theme = Theme.of(context);

    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        top: AppSpacing.xl,
        bottom: AppSpacing.sm,
      ),
      child: Text(title, style: theme.textTheme.titleLarge),
    );

    final batteryTips = battery == null ? null : tipsFor(battery.brand);
    final batteryWarn =
        battery != null &&
        !battery.unrestricted &&
        (batteryTips?.aggressive ?? false);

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
          section('Notifikasi'),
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
                  key: batteryKey,
                  leading: Icon(
                    batteryWarn
                        ? Icons.battery_alert_rounded
                        : Icons.battery_charging_full_rounded,
                    color: batteryWarn ? AppColors.warning : null,
                  ),
                  title: const Text('Agar pengingat tidak telat'),
                  subtitle: Text(
                    battery == null
                        ? 'Panduan pengaturan baterai'
                        : battery.unrestricted
                        ? 'Baterai tidak membatasi NOTS'
                        : batteryWarn
                        ? 'HP ${batteryTips!.brand} bisa mematikan pengingat '
                              '— ikuti panduan'
                        : 'Panduan pengaturan baterai',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.batteryGuide),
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
          section('Privasi & data'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: telemetryKey,
                  secondary: const Icon(Icons.insights_outlined),
                  title: const Text('Statistik & laporan crash'),
                  subtitle: const Text(
                    'Data pemakaian anonim, tanpa isi tugas atau pesan',
                  ),
                  value: telemetry,
                  onChanged: (v) =>
                      ref.read(telemetryProvider.notifier).set(enabled: v),
                ),
                SwitchListTile(
                  key: aiImprovementKey,
                  secondary: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Bantu tingkatkan AI'),
                  subtitle: const Text(
                    'Izinkan tim NOTS membaca laporan "hasil AI salah" '
                    'yang kamu kirim',
                  ),
                  value: consents?.aiImprovement ?? false,
                  onChanged: consents == null
                      ? null
                      : (v) {
                          final uid = ref.read(currentUidProvider);
                          if (uid == null) return;
                          unawaited(
                            ref
                                .read(accountRepositoryProvider)
                                .setAiImprovement(uid, enabled: v),
                          );
                        },
                ),
                ListTile(
                  key: exportKey,
                  leading: op == AccountOp.exporting
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_rounded),
                  title: const Text('Ekspor data saya'),
                  subtitle: const Text(
                    'File JSON berisi tugas & teks tangkapan',
                  ),
                  enabled: op == AccountOp.idle,
                  onTap: () async {
                    final error = await ref
                        .read(accountOpsProvider.notifier)
                        .export();
                    if (error != null) toast(error);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Kebijakan Privasi'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 20),
                  onTap: () => launchUrl(
                    SiteLinks.privacy,
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Syarat & Ketentuan'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 20),
                  onTap: () => launchUrl(
                    SiteLinks.terms,
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ),
          section('Akun'),
          Card(
            child: Column(
              children: [
                ListTile(
                  key: signOutKey,
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Keluar'),
                  enabled: op == AccountOp.idle,
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
                ListTile(
                  key: deleteKey,
                  leading: op == AccountOp.deleting
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.delete_forever_rounded,
                          color: AppColors.danger,
                        ),
                  title: const Text(
                    'Hapus akun',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  subtitle: const Text(
                    'Hapus akun & semua data secara permanen',
                  ),
                  enabled: op == AccountOp.idle,
                  onTap: () => confirmAndDeleteAccount(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
