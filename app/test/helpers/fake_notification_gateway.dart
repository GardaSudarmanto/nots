import 'package:nots/data/notifications/notification_gateway.dart';
import 'package:nots/data/prefs/app_prefs.dart';
import 'package:nots/domain/reminder_plan.dart';
import 'package:nots/domain/consent.dart';

/// Gateway notifikasi di memori: menyimpan jadwal & mencatat panggilan.
class FakeNotificationGateway implements NotificationGateway {
  FakeNotificationGateway({
    this.enabled = true,
    this.exactAlarmsAllowed = true,
    this.grantOnRequest = true,
  });

  bool enabled;
  bool exactAlarmsAllowed;
  bool grantOnRequest;

  /// id → notifikasi terjadwal.
  final Map<int, PlannedNotification> scheduled = {};

  /// id → apakah dijadwalkan sebagai alarm tepat.
  final Map<int, bool> exactById = {};

  /// Notifikasi asing (tanpa payload), mis. notifikasi uji.
  final Map<int, ScheduledNotification> foreign = {};

  int scheduleCalls = 0;
  int cancelCalls = 0;
  int requestPermissionCalls = 0;
  int requestExactCalls = 0;
  int openSettingsCalls = 0;
  int showTestCalls = 0;
  final List<Duration> scheduleTestCalls = [];

  @override
  Future<List<ScheduledNotification>> pending() async => [
    for (final n in scheduled.values)
      ScheduledNotification(
        id: n.id,
        title: n.title,
        body: n.body,
        payload: n.payload,
      ),
    ...foreign.values,
  ];

  @override
  Future<void> schedule(PlannedNotification n, {required bool exact}) async {
    scheduleCalls++;
    scheduled[n.id] = n;
    exactById[n.id] = exact;
  }

  @override
  Future<void> cancel(int id) async {
    cancelCalls++;
    scheduled.remove(id);
    exactById.remove(id);
    foreign.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
    exactById.clear();
    foreign.clear();
  }

  @override
  Future<NotificationPermissionStatus> permissionStatus() async =>
      NotificationPermissionStatus(
        enabled: enabled,
        exactAlarmsAllowed: exactAlarmsAllowed,
      );

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    if (grantOnRequest) enabled = true;
    return enabled;
  }

  @override
  Future<bool> requestExactAlarms() async {
    requestExactCalls++;
    exactAlarmsAllowed = true;
    return true;
  }

  @override
  Future<void> openSettings() async => openSettingsCalls++;

  @override
  Future<void> showTest() async => showTestCalls++;

  @override
  Future<void> scheduleTest(Duration after) async =>
      scheduleTestCalls.add(after);
}

class FakeAppPrefs implements AppPrefs {
  FakeAppPrefs({
    this.notificationPrePromptShown = false,
    this.acceptedPrivacyVersion = kPrivacyVersion,
    this.telemetryEnabled = true,
    this.firstReminderLogged = false,
  });

  @override
  bool notificationPrePromptShown;

  @override
  Future<void> markNotificationPrePromptShown() async =>
      notificationPrePromptShown = true;

  @override
  String? acceptedPrivacyVersion;

  @override
  Future<void> setAcceptedPrivacyVersion(String version) async =>
      acceptedPrivacyVersion = version;

  @override
  bool telemetryEnabled;

  @override
  Future<void> setTelemetryEnabled({required bool enabled}) async =>
      telemetryEnabled = enabled;

  @override
  bool firstReminderLogged;

  @override
  Future<void> markFirstReminderLogged() async => firstReminderLogged = true;

  @override
  bool clearCacheOnStart = false;

  @override
  Future<void> setClearCacheOnStart({required bool value}) async =>
      clearCacheOnStart = value;
}
