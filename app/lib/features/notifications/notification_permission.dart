import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/notifications/notification_providers.dart';
import '../../data/prefs/app_prefs.dart';
import '../../data/telemetry/telemetry.dart';

/// US-1.2: sebelum dialog izin sistem, jelaskan dulu kenapa NOTS butuh
/// notifikasi. Hanya sekali; setelahnya pengguna memakai banner/Pengaturan.
/// Mengembalikan true bila notifikasi aktif setelah proses ini.
Future<bool> ensureNotificationPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final gateway = ref.read(notificationGatewayProvider);
  final prefs = ref.read(appPrefsProvider);
  if ((await gateway.permissionStatus()).enabled) return true;
  if (prefs.notificationPrePromptShown || !context.mounted) return false;

  final allow = await showModalBottomSheet<bool>(
    context: context,
    isDismissible: true,
    isScrollControlled: true,
    builder: (ctx) => const _PrePromptSheet(),
  );
  await prefs.markNotificationPrePromptShown();
  if (allow != true) return false;

  final granted = await gateway.requestPermission();
  unawaited(
    ref.read(analyticsProvider).notifPermissionResult(granted: granted),
  );
  ref.invalidate(notificationStatusProvider);
  return granted;
}

class _PrePromptSheet extends StatelessWidget {
  const _PrePromptSheet();

  static const allowKey = Key('prePrompt.allow');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.ai,
              child: Icon(
                Icons.notifications_active_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Izinkan NOTS mengingatkanmu?',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Tanpa izin notifikasi, pengingat tenggat tidak akan muncul. '
              'NOTS hanya mengirim pengingat yang kamu setujui.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              key: allowKey,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Izinkan'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Nanti saja'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kunci publik untuk test.
abstract final class PrePromptKeys {
  static const allow = _PrePromptSheet.allowKey;
}

/// Banner di Daftar Pengingat bila notifikasi mati atau alarm tepat tidak
/// diizinkan (US-1.2, keputusan D-05).
class NotificationStatusBanner extends ConsumerWidget {
  const NotificationStatusBanner({super.key});

  static const actionKey = Key('notifBanner.action');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(notificationStatusProvider).value;
    if (status == null) return const SizedBox.shrink();
    final gateway = ref.read(notificationGatewayProvider);

    if (!status.enabled) {
      return _Banner(
        color: AppColors.danger,
        icon: Icons.notifications_off_rounded,
        text: 'Notifikasi mati — pengingat tidak akan muncul.',
        actionLabel: 'Nyalakan',
        onAction: () async {
          final granted = await gateway.requestPermission();
          // Ditolak permanen → dialog sistem tidak muncul lagi; buka pengaturan.
          if (!granted) await gateway.openSettings();
          ref.invalidate(notificationStatusProvider);
        },
      );
    }
    if (!status.exactAlarmsAllowed) {
      return _Banner(
        color: AppColors.warning,
        icon: Icons.schedule_rounded,
        text: 'Pengingat bisa telat beberapa menit.',
        actionLabel: 'Izinkan tepat waktu',
        onAction: () async {
          await gateway.requestExactAlarms();
          ref.invalidate(notificationStatusProvider);
        },
      );
    }
    return const SizedBox.shrink();
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final Color color;
  final IconData icon;
  final String text;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: color),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              key: NotificationStatusBanner.actionKey,
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
