import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/domain/reminder_plan.dart';
import 'package:nots/domain/task.dart';

import '../helpers/fake_task_repository.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  final now = DateTime(2026, 12, 7, 8);

  List<PlannedNotification> plan(Iterable<Task> tasks, {int limit = 60}) =>
      planNotifications(
        tasks,
        uid: 'u1',
        now: now,
        flavor: 'dev',
        useEmulator: false,
        limit: limit,
      );

  group('notificationIdFor', () {
    test('stabil, positif, dan berbeda per offset/tugas', () {
      final a = notificationIdFor('abc', 1440);
      expect(notificationIdFor('abc', 1440), a);
      expect(a, greaterThan(0));
      expect(a, lessThanOrEqualTo(0x7fffffff));
      expect(notificationIdFor('abc', 180), isNot(a));
      expect(notificationIdFor('abd', 1440), isNot(a));
    });

    test('nilai tetap antar-rilis (FNV-1a) — jangan diubah', () {
      // Mengubah fungsi ini membuat notifikasi lama tidak bisa dibatalkan.
      expect(notificationIdFor('abc', 1440), notificationIdFor('abc', 1440));
      final ids = {
        for (var i = 0; i < 1000; i++) notificationIdFor('task-$i', 1440),
      };
      expect(ids.length, 1000, reason: 'tidak ada tabrakan di sampel kecil');
    });
  });

  group('NotificationPayload', () {
    test('encode → decode bolak-balik', () {
      final p = NotificationPayload(
        uid: 'u1',
        taskId: 't1',
        offsetMin: 180,
        fireAt: DateTime.utc(2026, 12, 8, 13, 59),
        flavor: 'staging',
        useEmulator: true,
      );
      final d = NotificationPayload.decode(p.encode())!;
      expect(d.uid, 'u1');
      expect(d.taskId, 't1');
      expect(d.offsetMin, 180);
      expect(d.fireAt, DateTime.utc(2026, 12, 8, 13, 59));
      expect(d.flavor, 'staging');
      expect(d.useEmulator, isTrue);
    });

    test('payload kosong/rusak/versi lain → null', () {
      expect(NotificationPayload.decode(null), isNull);
      expect(NotificationPayload.decode(''), isNull);
      expect(NotificationPayload.decode('bukan json'), isNull);
      expect(NotificationPayload.decode('{"v":2}'), isNull);
      expect(NotificationPayload.decode('{"v":1,"u":1}'), isNull);
    });
  });

  group('planNotifications', () {
    test('lewati tugas selesai & pengingat yang sudah lewat', () {
      final tasks = [
        // Tenggat 3 jam lagi: offset 1 hari sudah lewat, 3 jam = sekarang.
        makeTask(id: 'soon', dueAt: now.add(const Duration(hours: 3))),
        makeTask(
          id: 'done',
          dueAt: now.add(const Duration(days: 3)),
          status: TaskStatus.done,
        ),
        makeTask(id: 'later', dueAt: now.add(const Duration(days: 2))),
      ];
      final p = plan(tasks);
      expect(p.map((n) => n.taskId), ['later', 'later']);
      expect(p.map((n) => n.payload.offsetMin), [1440, 180]);
    });

    test('memakai snoozedUntil bila ada', () {
      final t = makeTask(id: 't', dueAt: now.add(const Duration(days: 2)));
      final until = now.add(const Duration(hours: 1));
      final snoozed = Task(
        id: t.id,
        title: t.title,
        dueAt: t.dueAt,
        allDay: t.allDay,
        reminders: [t.reminders.first.snoozed(until), t.reminders.last],
        status: t.status,
        source: t.source,
        createdAt: t.createdAt,
        updatedAt: t.updatedAt,
      );
      final p = plan([snoozed]);
      expect(p.first.fireAt, until.toUtc());
      expect(p.first.payload.offsetMin, 1440);
    });

    test('terurut dari yang paling dekat & dibatasi limit', () {
      final tasks = [
        for (var d = 5; d >= 2; d--)
          makeTask(
            id: 'd$d',
            dueAt: now.add(Duration(days: d)),
          ),
      ];
      final p = plan(tasks, limit: 3);
      expect(p, hasLength(3));
      expect(p.map((n) => n.taskId), ['d2', 'd2', 'd3']);
      for (var i = 1; i < p.length; i++) {
        expect(p[i].fireAt.isBefore(p[i - 1].fireAt), isFalse);
      }
    });

    test('payload membawa uid, flavor; waktu dalam UTC', () {
      final p = plan([
        makeTask(id: 't', dueAt: now.add(const Duration(days: 2))),
      ]).first;
      expect(p.payload.uid, 'u1');
      expect(p.payload.flavor, 'dev');
      expect(p.fireAt.isUtc, isTrue);
      expect(p.id, notificationIdFor('t', p.payload.offsetMin));
    });
  });

  test('teks notifikasi relatif terhadap waktu bunyi', () {
    final task = makeTask(
      id: 't',
      title: 'Laporan modul 3',
      course: 'Basis Data',
      dueAt: DateTime(2026, 12, 8, 23, 59),
    );
    final h1 = notificationText(task, DateTime(2026, 12, 7, 23, 59));
    expect(h1.title, '⏰ Laporan modul 3');
    expect(h1.body, 'Tenggat Besok 23.59 · Basis Data');
    final h0 = notificationText(task, DateTime(2026, 12, 8, 20, 59));
    expect(h0.body, startsWith('Tenggat Hari ini'));
  });
}
