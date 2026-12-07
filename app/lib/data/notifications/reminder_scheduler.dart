import 'dart:async';

import '../../domain/reminder_plan.dart';
import '../../domain/task.dart';
import '../tasks/task_repository.dart';
import 'notification_gateway.dart';

class ReconcileResult {
  const ReconcileResult({required this.scheduled, required this.cancelled});

  final int scheduled;
  final int cancelled;

  @override
  String toString() => 'ReconcileResult(+$scheduled, -$cancelled)';
}

/// Menyamakan notifikasi terjadwal di perangkat dengan data tugas
/// (FR-22, FR-23). Idempoten: aman dipanggil kapan saja & berkali-kali.
///
/// Dipanggil saat daftar tugas berubah (termasuk dari perangkat lain), app
/// kembali ke depan, dan setelah login. Setelah reboot, plugin sendiri yang
/// menjadwal ulang notifikasi yang tersimpan.
class ReminderScheduler {
  ReminderScheduler(
    this._gateway, {
    required this.flavor,
    required this.useEmulator,
  });

  final NotificationGateway _gateway;
  final String flavor;
  final bool useEmulator;

  /// Rekonsiliasi dijalankan berurutan agar tidak saling tumpang-tindih.
  Future<void> _queue = Future.value();

  Future<ReconcileResult> reconcile({
    required String uid,
    required Iterable<Task> tasks,
    required DateTime now,
  }) => _serial(() => _reconcile(uid, tasks.toList(), now));

  /// Saat keluar akun: hapus semua notifikasi.
  Future<void> clear() => _serial(_gateway.cancelAll);

  Future<T> _serial<T>(Future<T> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<ReconcileResult> _reconcile(
    String uid,
    List<Task> tasks,
    DateTime now,
  ) async {
    final desired = {
      for (final p in planNotifications(
        tasks,
        uid: uid,
        now: now,
        flavor: flavor,
        useEmulator: useEmulator,
      ))
        p.id: p,
    };
    final pending = await _gateway.pending();
    final exact = (await _gateway.permissionStatus()).exactAlarmsAllowed;

    var cancelled = 0;
    final upToDate = <int>{};
    for (final s in pending) {
      final payload = s.payload;
      if (payload == null) continue; // bukan pengingat (mis. notifikasi uji)
      final want = desired[s.id];
      final keep =
          want != null &&
          payload.uid == uid &&
          want.sameAs(fireAt: payload.fireAt, title: s.title, body: s.body);
      if (keep) {
        upToDate.add(s.id);
      } else {
        await _gateway.cancel(s.id);
        cancelled++;
      }
    }

    var scheduled = 0;
    for (final p in desired.values) {
      if (upToDate.contains(p.id)) continue;
      await _gateway.schedule(p, exact: exact);
      scheduled++;
    }
    return ReconcileResult(scheduled: scheduled, cancelled: cancelled);
  }
}

/// Menangani tombol Snooze/Selesai dari notifikasi (US-5.2). Dipakai di
/// isolate utama maupun latar belakang (app tertutup) — tidak bergantung
/// pada UI atau Riverpod.
class NotificationActionHandler {
  NotificationActionHandler({
    required this.repository,
    required this.gateway,
    required this.flavor,
    required this.useEmulator,
    DateTime Function()? clock,
    this.snooze = kDefaultSnooze,
  }) : _clock = clock ?? DateTime.now;

  final TaskRepository repository;
  final NotificationGateway gateway;
  final String flavor;
  final bool useEmulator;
  final Duration snooze;
  final DateTime Function() _clock;

  /// Batas tunggu konfirmasi server. Perubahan sudah aman di cache lokal
  /// (SDK native) sebelum itu; kita hanya tidak menunggu selamanya.
  static const _serverWait = Duration(seconds: 3);

  Future<void> handle(NotificationTap tap) async {
    final p = tap.payload;
    final now = _clock();
    switch (tap.actionId) {
      case NotificationActions.done:
        await _bounded(
          repository.setDone(p.uid, p.taskId, done: true, now: now),
        );
        await _cancelAllFor(p.taskId);
      case NotificationActions.snooze:
        final until = now.add(snooze);
        final write = repository.snooze(
          p.uid,
          p.taskId,
          offsetMin: p.offsetMin,
          until: until,
          now: now,
        );
        // Jadwalkan langsung — jangan menunggu server.
        final task = await repository.getTask(p.uid, p.taskId);
        if (task != null && task.status == TaskStatus.active) {
          final text = notificationText(task, until);
          final exact = (await gateway.permissionStatus()).exactAlarmsAllowed;
          await gateway.schedule(
            PlannedNotification(
              id: notificationIdFor(p.taskId, p.offsetMin),
              title: text.title,
              body: text.body,
              payload: NotificationPayload(
                uid: p.uid,
                taskId: p.taskId,
                offsetMin: p.offsetMin,
                fireAt: until.toUtc(),
                flavor: flavor,
                useEmulator: useEmulator,
              ),
            ),
            exact: exact,
          );
        }
        await _bounded(write);
      default:
        break; // ketukan biasa ditangani navigasi UI
    }
  }

  Future<void> _cancelAllFor(String taskId) async {
    for (final s in await gateway.pending()) {
      if (s.payload?.taskId == taskId) await gateway.cancel(s.id);
    }
  }

  Future<void> _bounded(Future<void> f) =>
      f.timeout(_serverWait, onTimeout: () {});
}
