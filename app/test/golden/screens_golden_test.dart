@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/features/settings/battery_guide_screen.dart';

import '../helpers/fake_account.dart';
import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Golden test layar utama (S8). Font test (Ahem) membuat teks jadi balok —
/// yang dijaga tata letak, warna, dan komponen, bukan glyph.
///
/// Render berbeda antar-OS → hanya dibandingkan di Linux (CI). Perbarui:
/// `flutter test --update-goldens test/golden` (di Linux).
void main() {
  final skip = !Platform.isLinux;

  Future<void> phone(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('Selamat Datang', skip: skip, (t) async {
    await phone(t);
    await pumpNotsApp(t, auth: FakeAuthRepository());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/welcome.png'),
    );
  });

  testWidgets('Daftar Pengingat hari ini', skip: skip, (t) async {
    await phone(t);
    final tasks = FakeTaskRepository([
      makeTask(
        id: 'a',
        title: 'Laporan Praktikum',
        course: 'Fisika Dasar',
        dueAt: DateTime(2026, 12, 7, 23, 59),
        allDay: true,
        offsets: const [180],
      ),
      makeTask(
        id: 'b',
        title: 'Kuis 2',
        course: 'Kalkulus',
        dueAt: DateTime(2026, 12, 7, 13),
      ),
    ]);
    await pumpNotsApp(
      t,
      auth: FakeAuthRepository(initialUser: testUser),
      tasks: tasks,
      now: DateTime(2026, 12, 7, 8),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/reminders.png'),
    );
  });

  testWidgets('Pengaturan', skip: skip, (t) async {
    await phone(t);
    await pumpNotsApp(t, auth: FakeAuthRepository(initialUser: testUser));
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/settings.png'),
    );
  });

  testWidgets('Panduan baterai (Xiaomi)', skip: skip, (t) async {
    await phone(t);
    await pumpNotsApp(
      t,
      auth: FakeAuthRepository(initialUser: testUser),
      battery: FakeBatteryGuide(),
    );
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agar pengingat tidak telat'));
    await t.pumpAndSettle();
    expect(find.byType(BatteryGuideScreen), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/battery_xiaomi.png'),
    );
  });
}
