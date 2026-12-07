import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/data/notifications/notification_gateway.dart';
import 'package:nots/data/notifications/reminder_scheduler.dart';
import 'package:nots/domain/reminder_plan.dart';
import 'package:nots/domain/task.dart';

import '../helpers/fake_notification_gateway.dart';
import '../helpers/fake_task_repository.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  final now = DateTime(2026, 12, 7, 8);
  late FakeNotificationGateway gateway;
  late ReminderScheduler scheduler;

  setUp(() {
    gateway = FakeNotificationGateway();
    scheduler = ReminderScheduler(gateway, flavor: 'dev', useEmulator: false);
  });

  Task task(String id, {int days = 2, String title = 'Tugas'}) => makeTask(
    id: id,
    title: title,
    dueAt: now.add(Duration(days: days)),
  );

  Future<ReconcileResult> reconcile(List<Task> tasks, {String uid = 'u1'}) =>
      scheduler.reconcile(uid: uid, tasks: tasks, now: now);

  group('ReminderScheduler.reconcile', () {
    test('menjadwalkan pengingat baru', () async {
      final r = await reconcile([task('a'), task('b', days: 3)]);
      expect(r.scheduled, 4);
      expect(r.cancelled, 0);
      expect(gateway.scheduled.keys, {
        notificationIdFor('a', 1440),
        notificationIdFor('a', 180),
        notificationIdFor('b', 1440),
        notificationIdFor('b', 180),
      });
    });

    test('idempoten: yang sudah benar tidak dijadwal ulang', () async {
      final tasks = [task('a')];
      await reconcile(tasks);
      final calls = gateway.scheduleCalls;
      final r = await reconcile(tasks);
      expect(r.scheduled, 0);
      expect(r.cancelled, 0);
      expect(gateway.scheduleCalls, calls);
    });

    test('tugas diedit → dijadwal ulang dengan waktu/teks baru', () async {
      await reconcile([task('a')]);
      final r = await reconcile([task('a', days: 4, title: 'Baru')]);
      expect(r.cancelled, 2);
      expect(r.scheduled, 2);
      final n = gateway.scheduled[notificationIdFor('a', 1440)]!;
      expect(n.title, '⏰ Baru');
      expect(
        n.fireAt,
        now.add(const Duration(days: 3)).toUtc(),
        reason: '4 hari − 1 hari',
      );
    });

    test('tugas dihapus/selesai → notifikasinya dibatalkan', () async {
      await reconcile([task('a'), task('b')]);
      final r = await reconcile([task('b')]);
      expect(r.cancelled, 2);
      expect(gateway.scheduled.values.map((n) => n.taskId).toSet(), {'b'});
    });

    test('notifikasi milik akun lain dibatalkan', () async {
      await reconcile([task('a')], uid: 'lama');
      final r = await reconcile([task('a')], uid: 'baru');
      expect(r.cancelled, 2);
      expect(r.scheduled, 2);
      expect(
        gateway.scheduled.values.every((n) => n.payload.uid == 'baru'),
        isTrue,
      );
    });

    test('notifikasi tanpa payload (uji) dibiarkan', () async {
      gateway.foreign[1] = const ScheduledNotification(id: 1, title: 'Uji');
      await reconcile([]);
      expect(gateway.foreign.keys, [1]);
    });

    test('alarm tepat hanya bila diizinkan (D-05)', () async {
      gateway.exactAlarmsAllowed = false;
      await reconcile([task('a')]);
      expect(gateway.exactById.values, everyElement(isFalse));

      gateway.exactAlarmsAllowed = true;
      await reconcile([task('b')]);
      expect(gateway.exactById[notificationIdFor('b', 180)], isTrue);
    });

    test('clear menghapus semua notifikasi', () async {
      await reconcile([task('a')]);
      await scheduler.clear();
      expect(gateway.scheduled, isEmpty);
    });
  });

  group('NotificationActionHandler', () {
    late FakeTaskRepository repo;
    late NotificationActionHandler handler;
    final t = task('a');

    setUp(() {
      repo = FakeTaskRepository([t]);
      handler = NotificationActionHandler(
        repository: repo,
        gateway: gateway,
        flavor: 'dev',
        useEmulator: false,
        clock: () => now,
      );
    });

    NotificationTap tapFor(String? action, {int offsetMin = 1440}) =>
        NotificationTap(
          actionId: action,
          payload: NotificationPayload(
            uid: 'u1',
            taskId: 'a',
            offsetMin: offsetMin,
            fireAt: now.toUtc(),
            flavor: 'dev',
            useEmulator: false,
          ),
        );

    test('Selesai → tugas done & semua notifikasinya dibatalkan', () async {
      await reconcile([t, task('b')]);
      await handler.handle(tapFor(NotificationActions.done));
      expect(repo.all['a']!.status, TaskStatus.done);
      expect(repo.all['a']!.completedAt, now);
      expect(gateway.scheduled.values.map((n) => n.taskId).toSet(), {'b'});
    });

    test('Tunda 1 jam → snoozedUntil tersimpan & dijadwal ulang', () async {
      await handler.handle(tapFor(NotificationActions.snooze));
      final until = now.add(const Duration(hours: 1));
      final r = repo.all['a']!.reminders.firstWhere((r) => r.offsetMin == 1440);
      expect(r.snoozedUntil, until);
      final n = gateway.scheduled[notificationIdFor('a', 1440)]!;
      expect(n.fireAt, until.toUtc());

      // Rekonsiliasi berikutnya menganggapnya sudah benar.
      final res = await reconcile(repo.all.values.toList());
      expect(res.cancelled, 0);
    });

    test('ketukan biasa / aksi tak dikenal → tidak mengubah apa pun', () async {
      await handler.handle(tapFor(null));
      await handler.handle(tapFor('aneh'));
      expect(repo.all['a'], t);
      expect(gateway.scheduleCalls, 0);
    });
  });
}
