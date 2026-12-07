import '../../domain/reminder_plan.dart';

/// Notifikasi yang sudah terjadwal di perangkat.
class ScheduledNotification {
  const ScheduledNotification({
    required this.id,
    this.title,
    this.body,
    this.payload,
  });

  final int id;
  final String? title;
  final String? body;

  /// Null bila bukan notifikasi pengingat NOTS (mis. notifikasi uji).
  final NotificationPayload? payload;
}

class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.enabled,
    required this.exactAlarmsAllowed,
  });

  /// Izin notifikasi (Android 13+ `POST_NOTIFICATIONS`) & tidak dimatikan.
  final bool enabled;

  /// Android 12+: izin alarm tepat. False → pengingat bisa telat beberapa
  /// menit (dok 13, D-05).
  final bool exactAlarmsAllowed;
}

/// Ketukan pada notifikasi atau tombol aksinya.
class NotificationTap {
  const NotificationTap({required this.payload, this.actionId});

  final NotificationPayload payload;

  /// Null = ketukan pada badan notifikasi (buka detail tugas).
  final String? actionId;
}

/// Aksi tombol notifikasi (US-5.2).
abstract final class NotificationActions {
  static const snooze = 'snooze';
  static const done = 'done';
}

/// Abstraksi plugin notifikasi lokal agar logika bisa dites tanpa perangkat.
/// Implementasi: [LocalNotificationGateway].
abstract interface class NotificationGateway {
  Future<List<ScheduledNotification>> pending();

  /// [exact] = gunakan alarm tepat (bila diizinkan).
  Future<void> schedule(PlannedNotification n, {required bool exact});

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<NotificationPermissionStatus> permissionStatus();

  /// Meminta izin notifikasi (dialog sistem). Mengembalikan status baru.
  Future<bool> requestPermission();

  /// Membuka layar sistem "Alarm & pengingat".
  Future<bool> requestExactAlarms();

  /// Membuka pengaturan notifikasi app (bila izin sudah ditolak permanen).
  Future<void> openSettings();

  /// Notifikasi uji — langsung tampil.
  Future<void> showTest();

  /// Notifikasi uji terjadwal [after] dari sekarang (matriks uji dok 09 §3).
  Future<void> scheduleTest(Duration after);
}
