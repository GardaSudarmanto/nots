import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/data/extraction/extraction_repository.dart';
import 'package:nots/data/media/voice.dart';
import 'package:nots/domain/extraction.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/capture/capture_mode.dart';
import 'package:nots/features/capture/capture_text_screen.dart';
import 'package:nots/features/capture/capture_voice_screen.dart';
import 'package:nots/features/capture/review_screen.dart';
import 'package:nots/features/create/create_screen.dart';
import 'package:nots/features/reminders/reminders_screen.dart';
import 'package:nots/features/search/search_screen.dart';
import 'package:nots/features/tasks/task_detail_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_extraction_repository.dart';
import '../helpers/fake_media.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 7 — US-2.2 (Suara), US-6.1 (kuota), US-4.2 (Cari).
void main() {
  final now = DateTime(2026, 12, 7, 8);
  const spoken = 'eh jangan lupa asistensi PKM kamis jam dua siang';

  late FakeTaskRepository repo;
  late FakeExtractionRepository ai;
  late FakeVoiceRecorder mic;
  late FakeMediaUploader uploader;

  setUp(() {
    repo = FakeTaskRepository();
    ai = FakeExtractionRepository(
      proposals: [
        proposal(
          id: '0',
          title: 'Asistensi',
          course: 'PKM',
          dueAt: DateTime(2026, 12, 10, 14),
          sourceSpan: spoken,
        ),
      ],
    )..transcript = spoken;
    mic = FakeVoiceRecorder();
    uploader = FakeMediaUploader();
  });

  Future<void> pump(WidgetTester t) => pumpNotsApp(
    t,
    auth: FakeAuthRepository(initialUser: testUser),
    tasks: repo,
    now: now,
    extraction: ai,
    voiceRecorder: mic,
    uploader: uploader,
  );

  Future<void> tapKey(WidgetTester t, Key key) async {
    await t.ensureVisible(find.byKey(key));
    await t.pumpAndSettle();
    await t.tap(find.byKey(key));
    await t.pumpAndSettle();
  }

  Future<void> openVoice(WidgetTester t) async {
    await pump(t);
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await tapKey(t, CreateScreen.voiceKey);
  }

  /// Rekam [seconds] detik lalu berhenti (transkrip otomatis).
  Future<void> recordFor(WidgetTester t, int seconds) async {
    await t.tap(find.byKey(CaptureVoiceScreen.recordKey));
    await t.pump();
    mic.emitLevel(0.6);
    await t.pump(Duration(seconds: seconds));
    await t.ensureVisible(find.byKey(CaptureVoiceScreen.stopKey));
    await t.tap(find.byKey(CaptureVoiceScreen.stopKey));
    await t.pumpAndSettle();
  }

  group('Tangkap Suara (US-2.2)', () {
    testWidgets('rekam → transkrip bisa diedit → tinjau → setujui', (t) async {
      await openVoice(t);
      await t.tap(find.byKey(CaptureVoiceScreen.recordKey));
      await t.pump();
      mic.emitLevel(0.6);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('0:03 / 2:00'), findsOneWidget);

      await t.ensureVisible(find.byKey(CaptureVoiceScreen.stopKey));
      await t.tap(find.byKey(CaptureVoiceScreen.stopKey));
      await t.pumpAndSettle();

      final upload = uploader.uploads.single;
      expect(upload.contentType, 'audio/mp4');
      final call = ai.log.single;
      expect(call.type, 'voice');
      expect(call.storagePath, endsWith('${call.captureId}.m4a'));
      expect(find.text(spoken), findsOneWidget); // transkrip
      expect(find.text('Rekaman 0:03'), findsOneWidget);

      await tapKey(t, CaptureVoiceScreen.reviewKey);
      expect(find.byType(ReviewScreen), findsOneWidget);
      expect(ai.log, hasLength(1), reason: 'transkrip belum diubah');

      await tapKey(t, ReviewScreen.approveKey);
      final saved = repo.all.values.single;
      expect(saved.source, TaskSource.voice);
      expect(saved.sourceSnippet, spoken);
    });

    testWidgets('transkrip diedit → ekstrak ulang dari teks tanpa unggah', (
      t,
    ) async {
      await openVoice(t);
      await recordFor(t, 2);
      await t.enterText(
        find.byKey(CaptureVoiceScreen.transcriptKey),
        'asistensi PKM jumat jam dua siang',
      );
      await t.pump();
      await tapKey(t, CaptureVoiceScreen.reviewKey);

      expect(uploader.uploads, hasLength(1));
      expect(ai.log.map((c) => c.type), ['voice', 'voice']);
      expect(ai.log.last.storagePath, isNull);
      expect(ai.log.last.captureId, ai.log.first.captureId);
      expect(find.byType(ReviewScreen), findsOneWidget);
    });

    testWidgets('tidak terdengar → pesan; ketik manual lalu tinjau', (t) async {
      ai.transcript = '';
      await openVoice(t);
      await recordFor(t, 1);

      expect(find.text(CaptureVoiceScreen.emptyTranscript), findsOneWidget);
      FilledButton review() =>
          t.widget<FilledButton>(find.byKey(CaptureVoiceScreen.reviewKey));
      expect(review().onPressed, isNull);

      await t.enterText(
        find.byKey(CaptureVoiceScreen.transcriptKey),
        'kuis fisika besok jam 8',
      );
      await t.pump();
      expect(review().onPressed, isNotNull);
    });

    testWidgets('berhenti otomatis di 2 menit', (t) async {
      await openVoice(t);
      await t.tap(find.byKey(CaptureVoiceScreen.recordKey));
      await t.pump();
      await t.pump(kMaxRecording);
      await t.pumpAndSettle();

      expect(mic.recording, isFalse);
      expect(find.text('Rekaman 2:00'), findsOneWidget);
      expect(ai.log.single.type, 'voice');
    });

    testWidgets('batal saat merekam → tidak diunggah', (t) async {
      await openVoice(t);
      await t.tap(find.byKey(CaptureVoiceScreen.recordKey));
      await t.pump(const Duration(seconds: 1));
      await t.ensureVisible(find.byKey(CaptureVoiceScreen.cancelKey));
      await t.tap(find.byKey(CaptureVoiceScreen.cancelKey));
      await t.pumpAndSettle();

      expect(mic.cancels, 1);
      expect(uploader.uploads, isEmpty);
      expect(find.byKey(CaptureVoiceScreen.recordKey), findsOneWidget);
    });

    testWidgets('izin ditolak permanen → buka pengaturan / pakai Teks', (
      t,
    ) async {
      mic.permission = MicPermission.permanentlyDenied;
      await openVoice(t);
      await t.tap(find.byKey(CaptureVoiceScreen.recordKey));
      await t.pumpAndSettle();

      expect(find.text(CaptureVoiceScreen.deniedMessage), findsOneWidget);
      expect(mic.starts, 0);
      await tapKey(t, CaptureVoiceScreen.settingsKey);
      expect(mic.settingsOpened, 1);

      await tapKey(t, CaptureVoiceScreen.useTextKey);
      expect(find.byType(CaptureTextScreen), findsOneWidget);
    });

    testWidgets('segmen Teks → Suara dari layar Tangkap', (t) async {
      await pump(t);
      await t.tap(find.text('Buat'));
      await t.pumpAndSettle();
      await tapKey(t, CreateScreen.textKey);
      await tapKey(t, CaptureModeSegments.keyFor(CaptureKind.voice));
      expect(find.byType(CaptureVoiceScreen), findsOneWidget);
    });
  });

  group('Kuota (US-6.1)', () {
    testWidgets('sisa kuota tampil di tab Buat', (t) async {
      await pump(t);
      await t.tap(find.text('Buat'));
      await t.pumpAndSettle();
      expect(find.text('Sisa 27 dari 30 bulan ini'), findsOneWidget);
    });

    testWidgets('kuota habis → AI nonaktif, manual tetap bisa', (t) async {
      ai.quotaValue = Quota(
        used: 30,
        limit: 30,
        resetsAt: DateTime(2027), // tengah malam waktu perangkat
      );
      await pump(t);
      await t.tap(find.text('Buat'));
      await t.pumpAndSettle();

      expect(find.byKey(CreateScreen.quotaOutKey), findsOneWidget);
      expect(find.textContaining('1 Januari'), findsOneWidget);
      for (final key in [
        CreateScreen.textKey,
        CreateScreen.voiceKey,
        CreateScreen.photoKey,
      ]) {
        final tile = t.widget<ListTile>(
          find.descendant(of: find.byKey(key), matching: find.byType(ListTile)),
        );
        expect(tile.enabled, isFalse);
      }
      expect(find.textContaining('kuota habis'), findsNWidgets(3));

      await tapKey(t, CreateScreen.manualKey);
      expect(find.text('Pengingat baru'), findsWidgets);
    });

    testWidgets('kuota habis saat ekstraksi → pesan, tanpa Coba lagi', (
      t,
    ) async {
      ai.failure = ExtractionFailure.quotaExceeded;
      await openVoice(t);
      await recordFor(t, 1);
      expect(
        find.text(ExtractionFailure.quotaExceeded.message),
        findsOneWidget,
      );
      expect(find.byKey(CaptureTextScreen.retryKey), findsNothing);
    });
  });

  group('Cari (US-4.2)', () {
    setUp(() {
      repo.seed([
        makeTask(
          id: 't1',
          title: 'Asistensi',
          course: 'PKM',
          dueAt: DateTime(2026, 12, 10, 14),
          sourceSnippet: spoken,
        ),
        makeTask(
          id: 't2',
          title: 'UTS',
          course: 'Statistika',
          dueAt: DateTime(2026, 12, 15, 23, 59),
        ),
      ]);
    });

    testWidgets('cari isi pesan asli → hasil → detail menampilkan sumber', (
      t,
    ) async {
      await pump(t);
      await tapKey(t, RemindersScreen.searchKey);
      expect(find.byType(SearchScreen), findsOneWidget);

      await t.enterText(find.byKey(SearchScreen.fieldKey), 'dua siang');
      await t.pump();
      expect(find.text('1 tugas ditemukan'), findsOneWidget);
      expect(find.text('Asistensi'), findsOneWidget);
      expect(find.text('UTS'), findsNothing);

      await t.tap(find.text('Asistensi'));
      await t.pumpAndSettle();
      expect(find.byType(TaskDetailScreen), findsOneWidget);
      expect(find.text('Dari pesan'), findsOneWidget);
      expect(find.text('“$spoken”'), findsOneWidget);
    });

    testWidgets('tidak ada yang cocok → pesan', (t) async {
      await pump(t);
      await tapKey(t, RemindersScreen.searchKey);
      await t.enterText(find.byKey(SearchScreen.fieldKey), 'kalkulus');
      await t.pump();
      expect(
        find.text('Tidak ada tugas yang cocok dengan "kalkulus".'),
        findsOneWidget,
      );
    });
  });
}
