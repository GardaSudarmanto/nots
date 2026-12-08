@Tags(['shots'])
library;

// Alat bantu desain (bukan test): screenshot layar utama dengan font asli ke
// folder SHOTS_DIR. Jalankan:
//   SHOTS_DIR=/tmp/shots flutter test test/tool/shots_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/data/share/share_intake.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/create/create_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_media.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/fonts.dart';
import '../helpers/pump_app.dart';

void main() {
  final dir = Platform.environment['SHOTS_DIR'];

  Future<void> shot(WidgetTester t, String name) async {
    final element = find.byType(MaterialApp).evaluate().single;
    await t.runAsync(() async {
      final image = await captureImage(element);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(Uint8List.sublistView(bytes!));
    });
  }

  Future<void> phone(WidgetTester t) async {
    await t.runAsync(loadAppFonts);
    t.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  final now = DateTime(2026, 10, 26, 10, 20);
  final user = FakeAuthRepository(initialUser: testUser);

  testWidgets('home', skip: dir == null, (t) async {
    await phone(t);
    final tasks = FakeTaskRepository([
      makeTask(
        id: 'a',
        title: 'Unggah revisi proposal',
        course: 'Metodologi Penelitian',
        dueAt: DateTime(2026, 10, 26, 11),
      ),
      makeTask(
        id: 'b',
        title: 'Kuis Aljabar Linear',
        course: 'Bab 4 · Ruang vektor',
        dueAt: DateTime(2026, 10, 26, 16),
      ),
      makeTask(
        id: 'c',
        title: 'Cetak modul praktikum',
        course: 'Laboratorium Sistem',
        dueAt: DateTime(2026, 10, 26, 13),
        status: TaskStatus.done,
        completedAt: DateTime(2026, 10, 26, 9),
      ),
      makeTask(
        id: 'd',
        title: 'Baca jurnal untuk diskusi',
        course: 'Bahasa Indonesia',
        dueAt: DateTime(2026, 10, 27, 8),
      ),
    ]);
    await pumpNotsApp(t, auth: user, tasks: tasks, now: now);
    await shot(t, 'home');
  });

  testWidgets('capture text', skip: dir == null, (t) async {
    await phone(t);
    await pumpNotsApp(t, auth: user, now: now);
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await shot(t, 'create');
    await t.tap(find.byKey(CreateScreen.textKey));
    await t.pumpAndSettle();
    await t.enterText(
      find.byType(TextField).first,
      'Ingatkan kumpulkan laporan praktikum Fisika besok jam 3 sore lewat LMS.',
    );
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await shot(t, 'capture_text');
  });

  testWidgets('capture voice', skip: dir == null, (t) async {
    await phone(t);
    await pumpNotsApp(t, auth: user, now: now);
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(CreateScreen.voiceKey));
    await t.pumpAndSettle();
    await shot(t, 'capture_voice');
  });

  testWidgets('capture photo', skip: dir == null, (t) async {
    await phone(t);
    await pumpNotsApp(t, auth: user, now: now, ocr: FakeOcrService());
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(CreateScreen.photoKey));
    await t.pumpAndSettle();
    await shot(t, 'capture_photo');
  });

  testWidgets('share', skip: dir == null, (t) async {
    await phone(t);
    await pumpNotsApp(
      t,
      auth: user,
      now: now,
      shareSource: FakeShareSource(
        const SharedPayload.text(
          'Teman-teman, laporan praktikum Fisika dikumpulkan besok jam 3 '
          'sore lewat LMS ya. Jangan lupa!',
        ),
      ),
    );
    await t.pumpAndSettle();
    await shot(t, 'share');
  });
}
