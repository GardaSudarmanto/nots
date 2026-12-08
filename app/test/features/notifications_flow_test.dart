import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nots/data/notifications/notification_gateway.dart';
import 'package:nots/domain/reminder_plan.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/notifications/notification_permission.dart';
import 'package:nots/features/reminders/reminders_screen.dart';
import 'package:nots/features/settings/settings_screen.dart';
import 'package:nots/features/tasks/task_detail_screen.dart';
import 'package:nots/features/tasks/task_form_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_notification_gateway.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 3 — US-1.2, US-5.1, US-5.2 (docs/02-user-stories.md).
void main() {
  final now = DateTime(2026, 12, 7, 8);

  Future<FakeAuthRepository> pump(
    WidgetTester t, {
    required FakeNotificationGateway gateway,
    FakeTaskRepository? tasks,
    FakeAppPrefs? prefs,
    Stream<NotificationTap>? taps,
    NotificationTap? launchTap,
  }) async {
    final auth = FakeAuthRepository(initialUser: testUser);
    await pumpNotsApp(
      t,
      auth: auth,
      tasks: tasks,
      now: now,
      notifications: gateway,
      prefs: prefs,
      taps: taps,
      launchTap: launchTap,
    );
    return auth;
  }

  Future<void> createTask(WidgetTester t, String title) async {
    await t.tap(find.byKey(RemindersScreen.newTaskButtonKey));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(TaskFormKeys.title), title);
    await t.tap(find.byKey(TaskFormKeys.save));
    await t.pumpAndSettle();
  }

  NotificationTap tapFor(String taskId, {String? action}) => NotificationTap(
    actionId: action,
    payload: NotificationPayload(
      uid: testUser.uid,
      taskId: taskId,
      offsetMin: 1440,
      fireAt: now.toUtc(),
      flavor: 'dev',
      useEmulator: false,
    ),
  );

  group('Pre-prompt izin (US-1.2)', () {
    testWidgets('simpan pertama → pre-prompt → Izinkan → dijadwalkan', (
      t,
    ) async {
      final gateway = FakeNotificationGateway(enabled: false);
      final prefs = FakeAppPrefs();
      await pump(t, gateway: gateway, prefs: prefs);

      await createTask(t, 'Kuis Kalkulus');
      expect(find.text('Izinkan NOTS mengingatkanmu?'), findsOneWidget);

      await t.tap(find.byKey(PrePromptKeys.allow));
      await t.pumpAndSettle();

      expect(gateway.requestPermissionCalls, 1);
      expect(prefs.notificationPrePromptShown, isTrue);
      expect(find.text('Pengingat dijadwalkan 🎉'), findsOneWidget);
      expect(find.text('Kuis Kalkulus'), findsOneWidget);
      expect(gateway.scheduled, hasLength(2), reason: 'H-1 & 3 jam');
    });

    testWidgets('Nanti saja → tetap tersimpan, toast peringatan, sekali saja', (
      t,
    ) async {
      final gateway = FakeNotificationGateway(enabled: false);
      final prefs = FakeAppPrefs();
      await pump(t, gateway: gateway, prefs: prefs);

      await createTask(t, 'Tugas A');
      await t.tap(find.text('Nanti saja'));
      await t.pumpAndSettle();

      expect(gateway.requestPermissionCalls, 0);
      expect(
        find.text('Tersimpan, tapi notifikasi mati — pengingat tidak muncul.'),
        findsOneWidget,
      );
      expect(find.text('Tugas A'), findsOneWidget);

      // Tunggu toast hilang (FAB ikut bergeser saat snackbar tampil).
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();

      // Kedua kali: tidak ditanya lagi; banner merah yang mengingatkan.
      await createTask(t, 'Tugas B');
      expect(find.text('Izinkan NOTS mengingatkanmu?'), findsNothing);
      expect(
        find.text('Notifikasi mati — pengingat tidak akan muncul.'),
        findsOneWidget,
      );
    });

    testWidgets('izin sudah aktif → tidak ada pre-prompt', (t) async {
      final gateway = FakeNotificationGateway();
      await pump(t, gateway: gateway);
      await createTask(t, 'Tugas');
      expect(find.text('Izinkan NOTS mengingatkanmu?'), findsNothing);
      expect(find.text('Pengingat dijadwalkan 🎉'), findsOneWidget);
    });
  });

  group('Banner status', () {
    final seed = [
      makeTask(
        id: 't1',
        title: 'Esai',
        dueAt: now.add(const Duration(days: 2)),
      ),
    ];

    testWidgets('notifikasi mati → Nyalakan; ditolak → buka pengaturan', (
      t,
    ) async {
      final gateway = FakeNotificationGateway(
        enabled: false,
        grantOnRequest: false,
      );
      await pump(t, gateway: gateway, tasks: FakeTaskRepository(seed));

      expect(
        find.text('Notifikasi mati — pengingat tidak akan muncul.'),
        findsOneWidget,
      );
      await t.tap(find.byKey(NotificationStatusBanner.actionKey));
      await t.pumpAndSettle();
      expect(gateway.requestPermissionCalls, 1);
      expect(gateway.openSettingsCalls, 1);
    });

    testWidgets('alarm tepat tidak diizinkan → banner kuning hilang setelah '
        'diizinkan', (t) async {
      final gateway = FakeNotificationGateway(exactAlarmsAllowed: false);
      await pump(t, gateway: gateway, tasks: FakeTaskRepository(seed));

      expect(find.text('Pengingat bisa telat beberapa menit.'), findsOneWidget);
      await t.tap(find.byKey(NotificationStatusBanner.actionKey));
      await t.pumpAndSettle();
      expect(gateway.requestExactCalls, 1);
      expect(find.text('Pengingat bisa telat beberapa menit.'), findsNothing);
    });
  });

  group('Sinkronisasi (FR-22/23)', () {
    testWidgets('tugas yang ada dijadwalkan saat app dibuka; selesai → batal', (
      t,
    ) async {
      final gateway = FakeNotificationGateway();
      final repo = FakeTaskRepository([
        makeTask(id: 't1', dueAt: now.add(const Duration(days: 2))),
      ]);
      await pump(t, gateway: gateway, tasks: repo);
      expect(gateway.scheduled, hasLength(2));

      await repo.setDone(testUser.uid, 't1', done: true, now: now);
      await t.pumpAndSettle();
      expect(gateway.scheduled, isEmpty);
    });

    testWidgets('keluar akun → semua notifikasi dihapus', (t) async {
      final gateway = FakeNotificationGateway();
      final auth = await pump(
        t,
        gateway: gateway,
        tasks: FakeTaskRepository([
          makeTask(id: 't1', dueAt: now.add(const Duration(days: 2))),
        ]),
      );
      expect(gateway.scheduled, isNotEmpty);

      await auth.signOut();
      await t.pumpAndSettle();
      expect(gateway.scheduled, isEmpty);
    });
  });

  group('Ketukan notifikasi (US-5.1/5.2)', () {
    final seed = [
      makeTask(
        id: 't1',
        title: 'Laporan Basis Data',
        dueAt: now.add(const Duration(days: 2)),
      ),
    ];

    testWidgets('ketuk notifikasi → buka detail tugas', (t) async {
      final taps = StreamController<NotificationTap>();
      addTearDown(taps.close);
      await pump(
        t,
        gateway: FakeNotificationGateway(),
        tasks: FakeTaskRepository(seed),
        taps: taps.stream,
      );

      taps.add(tapFor('t1'));
      await t.pumpAndSettle();
      expect(find.byType(TaskDetailScreen), findsOneWidget);
      expect(find.text('Laporan Basis Data'), findsWidgets);
    });

    testWidgets('app dibuka dari notifikasi (cold start) → detail', (t) async {
      await pump(
        t,
        gateway: FakeNotificationGateway(),
        tasks: FakeTaskRepository(seed),
        launchTap: tapFor('t1'),
      );
      expect(find.byType(TaskDetailScreen), findsOneWidget);
    });

    testWidgets('tombol Selesai saat app terbuka → tugas selesai', (t) async {
      final taps = StreamController<NotificationTap>();
      addTearDown(taps.close);
      final repo = FakeTaskRepository(seed);
      final gateway = FakeNotificationGateway();
      await pump(t, gateway: gateway, tasks: repo, taps: taps.stream);

      taps.add(tapFor('t1', action: NotificationActions.done));
      await t.pumpAndSettle();
      expect(repo.all['t1']!.status, TaskStatus.done);
      expect(gateway.scheduled, isEmpty);
    });
  });

  testWidgets('Pengaturan: tombol uji notifikasi (matriks uji dok 09)', (
    t,
  ) async {
    final gateway = FakeNotificationGateway();
    await pump(t, gateway: gateway);
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();

    expect(find.text('Izin notifikasi'), findsOneWidget);
    await t.tap(find.byKey(SettingsScreen.testNowKey));
    await t.pumpAndSettle();
    expect(gateway.showTestCalls, 1);

    await t.ensureVisible(find.byKey(SettingsScreen.testLaterKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(SettingsScreen.testLaterKey));
    await t.pumpAndSettle();
    expect(gateway.scheduleTestCalls, [const Duration(minutes: 2)]);
    expect(
      find.text('Uji pengingat dijadwalkan 2 menit lagi.'),
      findsOneWidget,
    );
  });
}
