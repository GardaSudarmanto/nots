import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../core/utils/clock.dart';
import '../tasks/task_providers.dart';
import 'notification_gateway.dart';
import 'reminder_scheduler.dart';

/// Di-override di `bootstrap.dart` (plugin asli) dan di test (fake).
final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) =>
      throw UnimplementedError('notificationGatewayProvider belum di-override'),
);

/// Ketukan notifikasi saat app berjalan. Di-override di bootstrap.
final notificationTapsProvider = Provider<Stream<NotificationTap>>(
  (ref) => const Stream.empty(),
);

/// Ketukan yang MEMBUKA app dari kondisi tertutup (cold start).
final launchNotificationTapProvider = Provider<NotificationTap?>((ref) => null);

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  final config = ref.watch(appConfigProvider);
  return ReminderScheduler(
    ref.watch(notificationGatewayProvider),
    flavor: config.flavor.name,
    useEmulator: config.useEmulator,
  );
});

final notificationActionHandlerProvider = Provider<NotificationActionHandler>((
  ref,
) {
  final config = ref.watch(appConfigProvider);
  return NotificationActionHandler(
    repository: ref.watch(taskRepositoryProvider),
    gateway: ref.watch(notificationGatewayProvider),
    flavor: config.flavor.name,
    useEmulator: config.useEmulator,
    clock: ref.watch(clockProvider),
  );
});

/// Status izin; di-invalidate saat app kembali ke depan (pengguna mungkin
/// baru mengubah izin di pengaturan sistem).
final notificationStatusProvider = FutureProvider<NotificationPermissionStatus>(
  (ref) => ref.watch(notificationGatewayProvider).permissionStatus(),
);
