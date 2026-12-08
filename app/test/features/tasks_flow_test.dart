import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/tasks/task_card.dart';
import 'package:nots/features/create/create_screen.dart';
import 'package:nots/features/reminders/reminders_screen.dart';
import 'package:nots/features/tasks/task_detail_screen.dart';
import 'package:nots/features/tasks/task_form_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 2 — US-2.5, US-4.1, US-4.3 (docs/02-user-stories.md).
void main() {
  // Senin, 7 Des 2026, 08.00.
  final now = DateTime(2026, 12, 7, 8);

  Future<FakeTaskRepository> pumpSignedIn(
    WidgetTester t, [
    List<Task> seed = const [],
  ]) async {
    final tasks = FakeTaskRepository(seed);
    await pumpNotsApp(
      t,
      auth: FakeAuthRepository(initialUser: testUser),
      tasks: tasks,
      now: now,
    );
    return tasks;
  }

  Future<void> tapChip(WidgetTester t, String label) async {
    await t.tap(find.widgetWithText(ChoiceChip, label));
    await t.pumpAndSettle();
  }

  group('Buat manual (US-2.5)', () {
    testWidgets('isi judul → simpan → muncul di daftar (filter menyesuaikan)', (
      t,
    ) async {
      final repo = await pumpSignedIn(t);

      await t.tap(find.byKey(RemindersScreen.newTaskButtonKey));
      await t.pumpAndSettle();
      expect(find.text('Pengingat baru'), findsWidgets);

      await t.enterText(
        find.byKey(TaskFormKeys.title),
        'Laporan praktikum modul 3',
      );
      await t.enterText(
        find.widgetWithText(TextField, 'Mata kuliah (opsional)'),
        'Basis Data',
      );
      await t.tap(find.byKey(TaskFormKeys.save));
      await t.pumpAndSettle();

      // Default: besok 23.59, pengingat 1 hari + 3 jam sebelum.
      final saved = repo.all.values.single;
      expect(saved.title, 'Laporan praktikum modul 3');
      expect(saved.course, 'Basis Data');
      expect(saved.dueAt, DateTime(2026, 12, 8, 23, 59));
      expect(saved.allDay, isTrue);
      expect(saved.reminders.map((r) => r.offsetMin), [1440, 180]);

      expect(find.text('Pengingat dijadwalkan 🎉'), findsOneWidget);
      expect(find.text('Laporan praktikum modul 3'), findsOneWidget);
      expect(find.text('Basis Data'), findsOneWidget);
      expect(find.text('Besok, 8 Desember'), findsOneWidget);
      expect(find.text('Tanpa jam'), findsOneWidget);
      final besok = t.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Besok'),
      );
      expect(
        besok.selected,
        isTrue,
        reason: 'filter pindah agar tugas baru terlihat',
      );
    });

    testWidgets('judul kosong → pesan error, tidak tersimpan', (t) async {
      final repo = await pumpSignedIn(t);
      await t.tap(find.byKey(RemindersScreen.newTaskButtonKey));
      await t.pumpAndSettle();

      await t.tap(find.byKey(TaskFormKeys.save));
      await t.pumpAndSettle();

      expect(find.text('Judul tugas wajib diisi.'), findsOneWidget);
      expect(repo.all, isEmpty);
    });

    testWidgets('tab Buat → Tulis manual membuka form', (t) async {
      await pumpSignedIn(t);
      await t.tap(find.text('Buat'));
      await t.pumpAndSettle();
      // Semua jalur tangkap aktif sejak S7.
      expect(find.textContaining('segera hadir'), findsNothing);

      await t.tap(find.byKey(CreateScreen.manualKey));
      await t.pumpAndSettle();
      expect(find.byKey(TaskFormKeys.title), findsOneWidget);
    });
  });

  group('Daftar & filter (US-4.1)', () {
    final seed = [
      makeTask(
        id: 'a',
        title: 'Kuis Kalkulus',
        dueAt: DateTime(2026, 12, 7, 10),
      ),
      makeTask(
        id: 'b',
        title: 'Laporan lama',
        dueAt: DateTime(2026, 12, 6, 23, 59),
      ),
      makeTask(
        id: 'c',
        title: 'Tugas PBO',
        course: 'PBO',
        dueAt: DateTime(2026, 12, 11, 23, 59),
      ),
      makeTask(
        id: 'd',
        title: 'Sudah beres',
        dueAt: DateTime(2026, 12, 5),
        status: TaskStatus.done,
        completedAt: DateTime(2026, 12, 5),
      ),
    ];

    testWidgets('Hari ini: terlambat di atas, chip urgensi tampil', (t) async {
      await pumpSignedIn(t, seed);

      expect(find.text('Laporan lama'), findsOneWidget);
      expect(find.text('Kuis Kalkulus'), findsOneWidget);
      expect(find.text('Tugas PBO'), findsNothing);
      expect(find.text('Terlambat 8 jam'), findsOneWidget);
      expect(find.text('Mendekati tenggat'), findsOneWidget);
      // Urutan: terlambat dulu.
      expect(
        t.getTopLeft(find.text('Laporan lama')).dy,
        lessThan(t.getTopLeft(find.text('Kuis Kalkulus')).dy),
      );
    });

    testWidgets('pindah filter: 7 hari, Selesai, Besok kosong', (t) async {
      await pumpSignedIn(t, seed);

      await tapChip(t, '7 hari');
      await t.scrollUntilVisible(
        find.text('PBO'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('PBO'), findsOneWidget);
      expect(find.text('Jumat, 11 Desember'), findsOneWidget);

      await tapChip(t, 'Selesai');
      expect(find.text('Sudah beres'), findsOneWidget);
      expect(find.text('Kuis Kalkulus'), findsNothing);

      await tapChip(t, 'Besok');
      expect(find.text('Besok kosong.'), findsOneWidget);
    });

    testWidgets('centang selesai dari kartu + Urungkan', (t) async {
      final repo = await pumpSignedIn(t, seed);

      final kuisCard = find.ancestor(
        of: find.text('Kuis Kalkulus'),
        matching: find.byType(TaskCard),
      );
      await t.tap(
        find.descendant(of: kuisCard, matching: find.byType(Checkbox)),
      );
      await t.pumpAndSettle();

      expect(repo.all['a']!.status, TaskStatus.done);
      expect(find.text('Kuis Kalkulus'), findsNothing);
      expect(find.text('Tugas ditandai selesai.'), findsOneWidget);

      await t.tap(find.text('Urungkan'));
      await t.pumpAndSettle();
      expect(repo.all['a']!.status, TaskStatus.active);
      expect(find.text('Kuis Kalkulus'), findsOneWidget);
    });
  });

  group('Detail, edit, hapus (US-4.3)', () {
    final seed = [
      makeTask(
        id: 'c',
        title: 'Tugas PBO',
        course: 'PBO',
        dueAt: DateTime(2026, 12, 7, 23, 59),
      ),
    ];

    testWidgets('detail menampilkan tenggat & pengingat', (t) async {
      await pumpSignedIn(t, seed);
      await t.tap(find.text('Tugas PBO'));
      await t.pumpAndSettle();

      expect(find.byType(TaskDetailScreen), findsOneWidget);
      expect(find.text('Senin, 7 Desember 2026 · 23.59'), findsOneWidget);
      expect(find.text('1 hari sebelum · sudah lewat'), findsOneWidget);
      expect(find.text('3 jam sebelum · Hari ini 20.59'), findsOneWidget);
    });

    testWidgets('edit judul → kembali ke detail dengan judul baru', (t) async {
      final repo = await pumpSignedIn(t, seed);
      await t.tap(find.text('Tugas PBO'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(TaskDetailScreen.editKey));
      await t.pumpAndSettle();

      expect(find.text('Ubah tugas'), findsOneWidget);
      await t.enterText(find.byKey(TaskFormKeys.title), 'Tugas PBO modul 5');
      await t.tap(find.byKey(TaskFormKeys.save));
      await t.pumpAndSettle();

      expect(repo.all['c']!.title, 'Tugas PBO modul 5');
      expect(find.byType(TaskDetailScreen), findsOneWidget);
      expect(find.text('Tugas PBO modul 5'), findsOneWidget);
      expect(find.text('Perubahan disimpan.'), findsOneWidget);
    });

    testWidgets('hapus dengan konfirmasi → hilang dari daftar → Urungkan', (
      t,
    ) async {
      final repo = await pumpSignedIn(t, seed);
      await t.tap(find.text('Tugas PBO'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(TaskDetailScreen.deleteKey));
      await t.pumpAndSettle();
      expect(find.text('Hapus tugas ini?'), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, 'Hapus'));
      await t.pumpAndSettle();

      expect(repo.all['c']!.status, TaskStatus.deleted);
      expect(find.byType(TaskDetailScreen), findsNothing);
      expect(find.text('Tugas dihapus.'), findsOneWidget);

      await t.tap(find.text('Urungkan'));
      await t.pumpAndSettle();
      expect(repo.all['c']!.status, TaskStatus.active);
      expect(find.text('Tugas PBO'), findsOneWidget);
    });

    testWidgets('batal hapus → tetap di detail', (t) async {
      final repo = await pumpSignedIn(t, seed);
      await t.tap(find.text('Tugas PBO'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(TaskDetailScreen.deleteKey));
      await t.pumpAndSettle();
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();

      expect(repo.all['c']!.status, TaskStatus.active);
      expect(find.byType(TaskDetailScreen), findsOneWidget);
    });

    testWidgets('tandai selesai dari detail', (t) async {
      final repo = await pumpSignedIn(t, seed);
      await t.tap(find.text('Tugas PBO'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(TaskDetailScreen.toggleDoneKey));
      await t.pumpAndSettle();

      expect(repo.all['c']!.status, TaskStatus.done);
      expect(find.byType(TaskDetailScreen), findsNothing);
      expect(find.text('Tugas ditandai selesai.'), findsOneWidget);
    });
  });
}
