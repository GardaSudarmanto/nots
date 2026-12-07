import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/domain/extraction.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/capture/capture_text_screen.dart';
import 'package:nots/features/capture/review_screen.dart';
import 'package:nots/features/create/create_screen.dart';
import 'package:nots/features/tasks/task_form_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_extraction_repository.dart';
import '../helpers/fake_notification_gateway.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 5 — US-2.1, US-3.1–3.4 (docs/02-user-stories.md).
void main() {
  // Senin, 7 Des 2026, 08.00.
  final now = DateTime(2026, 12, 7, 8);
  const message = 'UTS Statistika 15/12, kuis Kalkulus rabu depan jam 7 pagi';

  late FakeTaskRepository repo;
  late FakeExtractionRepository ai;
  late FakeNotificationGateway notifications;

  setUp(() {
    repo = FakeTaskRepository();
    notifications = FakeNotificationGateway();
    ai = FakeExtractionRepository(
      proposals: [
        proposal(
          id: '0',
          title: 'UTS',
          course: 'Statistika',
          dueAt: DateTime(2026, 12, 15, 23, 59),
          allDay: true,
          reasons: [ReviewReason.noTime],
          sourceSpan: 'UTS Statistika 15/12',
        ),
        proposal(
          id: '1',
          title: 'Kuis',
          course: 'Kalkulus',
          dueAt: DateTime(2026, 12, 16, 7),
          reasons: [ReviewReason.ambiguousDate],
        ),
      ],
    );
  });

  Future<void> openCapture(WidgetTester t) async {
    await pumpNotsApp(
      t,
      auth: FakeAuthRepository(initialUser: testUser),
      tasks: repo,
      now: now,
      notifications: notifications,
      extraction: ai,
    );
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(CreateScreen.textKey));
    await t.pumpAndSettle();
  }

  Future<void> submit(WidgetTester t, String text) async {
    await t.enterText(find.byKey(CaptureTextScreen.textKey), text);
    await t.pump();
    await t.ensureVisible(find.byKey(CaptureTextScreen.submitKey));
    await t.tap(find.byKey(CaptureTextScreen.submitKey));
    await t.pumpAndSettle();
  }

  FilledButton approveButton(WidgetTester t) =>
      t.widget<FilledButton>(find.byKey(ReviewScreen.approveKey));

  Future<void> tapApprove(WidgetTester t) async {
    await t.ensureVisible(find.byKey(ReviewScreen.approveKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(ReviewScreen.approveKey));
    await t.pumpAndSettle();
  }

  group('Tangkap teks (US-2.1)', () {
    testWidgets('tombol nonaktif bila kosong/terlalu pendek/terlalu panjang', (
      t,
    ) async {
      await openCapture(t);
      FilledButton button() =>
          t.widget<FilledButton>(find.byKey(CaptureTextScreen.submitKey));
      expect(button().onPressed, isNull);
      expect(find.text('Sisa AI: 27/30 bulan ini'), findsOneWidget);

      await t.enterText(find.byKey(CaptureTextScreen.textKey), 'abc');
      await t.pump();
      expect(button().onPressed, isNull);

      await t.enterText(find.byKey(CaptureTextScreen.textKey), 'a' * 5001);
      await t.pump();
      expect(button().onPressed, isNull);
      expect(
        find.text('Terlalu panjang, potong bagian yang berisi tugas saja.'),
        findsOneWidget,
      );

      await t.enterText(find.byKey(CaptureTextScreen.textKey), message);
      await t.pump();
      expect(button().onPressed, isNotNull);
    });

    testWidgets('indikator "AI menganalisis…" selama menunggu', (t) async {
      ai.gate = Completer<void>();
      await openCapture(t);
      await t.enterText(find.byKey(CaptureTextScreen.textKey), message);
      await t.pump();
      await t.tap(find.byKey(CaptureTextScreen.submitKey));
      await t.pump();
      expect(find.text('AI menganalisis…'), findsOneWidget);

      ai.gate!.complete();
      await t.pumpAndSettle();
      expect(find.byType(ReviewScreen), findsOneWidget);
    });

    testWidgets('kuota habis → pesan, tanpa Coba lagi', (t) async {
      ai.failure = ExtractionFailure.quotaExceeded;
      await openCapture(t);
      await submit(t, message);
      expect(
        find.text(ExtractionFailure.quotaExceeded.message),
        findsOneWidget,
      );
      expect(find.byKey(CaptureTextScreen.retryKey), findsNothing);
      expect(find.text('Sisa AI: 0/30 bulan ini'), findsOneWidget);
    });

    testWidgets('AI sibuk → Coba lagi berhasil; Isi manual tersedia', (
      t,
    ) async {
      ai.failure = ExtractionFailure.aiUnavailable;
      await openCapture(t);
      await submit(t, message);
      expect(
        find.text(ExtractionFailure.aiUnavailable.message),
        findsOneWidget,
      );
      expect(find.byKey(CaptureTextScreen.manualKey), findsOneWidget);

      ai.failure = null;
      await t.tap(find.byKey(CaptureTextScreen.retryKey));
      await t.pumpAndSettle();
      expect(find.byType(ReviewScreen), findsOneWidget);
    });
  });

  group('Tinjau & setujui (US-3.1–3.4)', () {
    testWidgets('dua usulan → edit → setujui → tersimpan & dijadwalkan', (
      t,
    ) async {
      await openCapture(t);
      await submit(t, message);

      expect(find.text('Tinjau 2 usulan'), findsOneWidget);
      expect(
        find.text('AI bisa salah. Cek dulu sebelum dijadwalkan.'),
        findsOneWidget,
      );
      expect(find.text('Perlu dicek'), findsNWidgets(2));
      expect(find.text('Jam tidak disebut'), findsOneWidget);
      expect(find.text('Tanpa jam · 23.59'), findsOneWidget);

      final firstId = ai.calls.single.captureId;
      await t.enterText(
        find.byKey(ReviewScreen.titleKey('$firstId-0')),
        'UTS Statistika',
      );
      await t.pump();
      await tapApprove(t);

      expect(find.text('2 pengingat dijadwalkan 🎉'), findsOneWidget);
      final saved = repo.all.values.toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
      expect(saved.map((s) => s.title), ['UTS Statistika', 'Kuis']);
      expect(
        saved.every((s) => s.aiAssisted && s.captureId == firstId),
        isTrue,
      );
      expect(saved.first.allDay, isTrue);
      expect(saved.first.source, TaskSource.text);
      expect(notifications.scheduled, hasLength(4), reason: '2 tugas × 2');
      expect(find.text('UTS Statistika'), findsOneWidget, reason: 'di daftar');
    });

    testWidgets('uncentang satu usulan → hanya satu yang disimpan', (t) async {
      await openCapture(t);
      await submit(t, message);
      final id = ai.calls.single.captureId;
      await t.tap(find.byKey(ReviewScreen.checkKey('$id-1')));
      await t.pump();
      expect(find.text('Setujui dan jadwalkan'), findsOneWidget);

      await tapApprove(t);
      expect(repo.all.values.map((s) => s.title), ['UTS']);
      expect(find.text('Pengingat dijadwalkan 🎉'), findsOneWidget);
    });

    testWidgets('tanpa tanggal → Setujui nonaktif sampai tanggal dipilih', (
      t,
    ) async {
      ai.proposals = [
        proposal(
          id: '0',
          title: 'Presentasi kelompok',
          reasons: [ReviewReason.missingField, ReviewReason.ambiguousDate],
        ),
      ];
      await openCapture(t);
      await submit(t, 'Presentasi kelompok minggu depan');

      expect(approveButton(t).onPressed, isNull);
      expect(find.text('Pilih tanggal tenggat.'), findsOneWidget);

      final id = ai.calls.single.captureId;
      await t.tap(find.byKey(ReviewScreen.dateKey('$id-0')));
      await t.pumpAndSettle();
      await t.tap(find.text('14'));
      await t.tap(
        find
            .descendant(
              of: find.byType(DatePickerDialog),
              matching: find.byType(TextButton),
            )
            .last,
      );
      await t.pumpAndSettle();

      expect(find.text('Perlu dicek'), findsNothing);
      expect(approveButton(t).onPressed, isNotNull);
      await tapApprove(t);
      expect(repo.all.values.single.dueAt, DateTime(2026, 12, 14, 23, 59));
    });

    testWidgets('0 usulan → "Tidak ketemu tugas" → Isi manual', (t) async {
      ai.proposals = [];
      await openCapture(t);
      await submit(t, 'Halo semua, terima kasih 🙏');
      expect(find.text('Tidak ketemu tugas di pesan ini.'), findsOneWidget);

      await t.tap(find.byKey(ReviewScreen.manualKey));
      await t.pumpAndSettle();
      expect(find.byKey(TaskFormKeys.title), findsOneWidget);
    });

    testWidgets('Ubah teks → ekstrak ulang memakai captureId yang sama', (
      t,
    ) async {
      await openCapture(t);
      await submit(t, message);
      await t.tap(find.byKey(ReviewScreen.editTextKey));
      await t.pumpAndSettle();
      expect(find.byType(CaptureTextScreen), findsOneWidget);

      await submit(t, '$message, tambahan');
      expect(ai.calls, hasLength(2));
      expect(ai.calls.first.captureId, ai.calls.last.captureId);
      expect(ai.calls.last.text, endsWith('tambahan'));
    });
  });
}
