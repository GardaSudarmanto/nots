import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/reminder_plan.dart';
import 'notification_gateway.dart';

/// Implementasi [NotificationGateway] dengan flutter_local_notifications.
///
/// Waktu dijadwalkan sebagai instan absolut **UTC**, sehingga pergantian zona
/// waktu perangkat (WIB → WITA) tidak menggeser pengingat (TC-07).
class LocalNotificationGateway implements NotificationGateway {
  LocalNotificationGateway(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  static const channelId = 'reminders';

  /// ID notifikasi uji. Tanpa payload, jadi diabaikan rekonsiliasi.
  static const _testId = 1;

  static const _androidActions = [
    AndroidNotificationAction(
      NotificationActions.snooze,
      'Tunda 1 jam',
      cancelNotification: true,
    ),
    AndroidNotificationAction(
      NotificationActions.done,
      'Selesai',
      cancelNotification: true,
    ),
  ];

  static NotificationDetails _details({bool withActions = true}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Pengingat tugas',
          channelDescription: 'Pengingat tenggat tugas kuliah',
          icon: 'ic_stat_nots',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
          actions: withActions ? _androidActions : null,
        ),
        iOS: const DarwinNotificationDetails(categoryIdentifier: 'reminder'),
      );

  /// Inisialisasi plugin. Panggil sekali di isolate utama (bootstrap) dan
  /// juga di isolate latar belakang sebelum memakai gateway.
  static Future<void> initialize(
    FlutterLocalNotificationsPlugin plugin, {
    DidReceiveNotificationResponseCallback? onTap,
    DidReceiveBackgroundNotificationResponseCallback? onBackgroundTap,
  }) async {
    tzdata.initializeTimeZones();
    await plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('ic_stat_nots'),
        iOS: DarwinInitializationSettings(
          // Izin diminta lewat pre-prompt (US-1.2), bukan saat start.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              'reminder',
              actions: [
                DarwinNotificationAction.plain(
                  NotificationActions.snooze,
                  'Tunda 1 jam',
                ),
                DarwinNotificationAction.plain(
                  NotificationActions.done,
                  'Selesai',
                ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: onTap,
      onDidReceiveBackgroundNotificationResponse: onBackgroundTap,
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<List<ScheduledNotification>> pending() async => [
    for (final r in await _plugin.pendingNotificationRequests())
      ScheduledNotification(
        id: r.id,
        title: r.title,
        body: r.body,
        payload: NotificationPayload.decode(r.payload),
      ),
  ];

  @override
  Future<void> schedule(PlannedNotification n, {required bool exact}) =>
      _plugin.zonedSchedule(
        id: n.id,
        title: n.title,
        body: n.body,
        payload: n.payload.encode(),
        scheduledDate: tz.TZDateTime.from(n.fireAt.toUtc(), tz.UTC),
        notificationDetails: _details(),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<NotificationPermissionStatus> permissionStatus() async {
    if (Platform.isAndroid) {
      final android = _android;
      return NotificationPermissionStatus(
        enabled: await android?.areNotificationsEnabled() ?? false,
        exactAlarmsAllowed:
            await android?.canScheduleExactNotifications() ?? false,
      );
    }
    final perms = await _ios?.checkPermissions();
    return NotificationPermissionStatus(
      enabled: perms?.isEnabled ?? false,
      exactAlarmsAllowed: true, // iOS tidak membedakan
    );
  }

  @override
  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      return await _android?.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  @override
  Future<bool> requestExactAlarms() async =>
      await _android?.requestExactAlarmsPermission() ?? true;

  @override
  Future<void> openSettings() async {
    try {
      await _plugin.openAppNotificationSettings();
    } on UnimplementedError {
      // Platform tidak mendukung — abaikan.
    }
  }

  @override
  Future<void> showTest() => _plugin.show(
    id: _testId,
    title: '🔔 Notifikasi NOTS berfungsi',
    body: 'Pengingat tugasmu akan muncul seperti ini.',
    notificationDetails: _details(withActions: false),
  );

  @override
  Future<void> scheduleTest(Duration after) => _plugin.zonedSchedule(
    id: _testId + 1,
    title: '⏰ Uji pengingat',
    body: 'Dijadwalkan ${after.inMinutes} menit lalu. Tepat waktu?',
    scheduledDate: tz.TZDateTime.now(tz.UTC).add(after),
    notificationDetails: _details(withActions: false),
    androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
  );
}
