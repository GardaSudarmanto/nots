import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../core/env/firebase_init.dart';
import '../../core/env/flavor.dart';
import '../../domain/reminder_plan.dart';
import '../tasks/firestore_task_repository.dart';
import 'local_notification_gateway.dart';
import 'notification_gateway.dart';
import 'reminder_scheduler.dart';

/// Dipanggil plugin saat tombol aksi notifikasi ditekan ketika app TIDAK
/// di depan (bahkan tertutup). Berjalan di isolate terpisah tanpa UI,
/// jadi semua dependensi dibuat ulang di sini.
@pragma('vm:entry-point')
Future<void> notificationBackgroundHandler(
  NotificationResponse response,
) async {
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  final tap = tapFromResponse(response);
  if (tap == null || tap.actionId == null) return;

  final flavor = Flavor.values.firstWhere(
    (f) => f.name == tap.payload.flavor,
    orElse: () => Flavor.prod,
  );
  final config = AppConfig(
    flavor: flavor,
    useEmulator: tap.payload.useEmulator,
  );

  await initializeDateFormatting('id_ID');
  final firestore = await initFirebase(config);
  final plugin = FlutterLocalNotificationsPlugin();
  await LocalNotificationGateway.initialize(plugin);

  await NotificationActionHandler(
    repository: FirestoreTaskRepository(firestore),
    gateway: LocalNotificationGateway(plugin),
    flavor: flavor.name,
    useEmulator: config.useEmulator,
  ).handle(tap);
}

/// Ubah respons plugin menjadi [NotificationTap]; null bila bukan pengingat.
NotificationTap? tapFromResponse(NotificationResponse r) {
  final payload = NotificationPayload.decode(r.payload);
  if (payload == null) return null;
  final action = r.actionId;
  return NotificationTap(
    payload: payload,
    actionId: action == null || action.isEmpty ? null : action,
  );
}
