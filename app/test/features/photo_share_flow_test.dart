import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/data/extraction/extraction_repository.dart';
import 'package:nots/data/media/media.dart';
import 'package:nots/data/share/share_intake.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/features/capture/capture_photo_screen.dart';
import 'package:nots/features/capture/review_screen.dart';
import 'package:nots/features/capture/share_screen.dart';
import 'package:nots/features/create/create_screen.dart';
import 'package:nots/features/onboarding/welcome_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_extraction_repository.dart';
import '../helpers/fake_media.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 6 — US-2.3 (Foto), US-2.4 (Share).
void main() {
  final now = DateTime(2026, 12, 7, 8);
  const ocrText = 'TUGAS 2 Basis Data\nDeadline: 20 Des 2026 pukul 10.00';

  late FakeTaskRepository repo;
  late FakeExtractionRepository ai;
  late FakePhotoPicker picker;
  late FakeOcrService ocr;
  late FakeMediaUploader uploader;

  setUp(() {
    repo = FakeTaskRepository();
    ai = FakeExtractionRepository(
      proposals: [
        proposal(
          id: '0',
          title: 'Tugas 2',
          course: 'Basis Data',
          dueAt: DateTime(2026, 12, 20, 10),
        ),
      ],
    );
    picker = FakePhotoPicker(fakeJpeg);
    ocr = FakeOcrService(ocrText);
    uploader = FakeMediaUploader();
  });

  Future<void> pump(
    WidgetTester t, {
    FakeAuthRepository? auth,
    FakeShareSource? share,
  }) => pumpNotsApp(
    t,
    auth: auth ?? FakeAuthRepository(initialUser: testUser),
    tasks: repo,
    now: now,
    extraction: ai,
    photoPicker: picker,
    ocr: ocr,
    uploader: uploader,
    shareSource: share,
  );

  Future<void> openPhoto(WidgetTester t) async {
    await pump(t);
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(CreateScreen.photoKey));
    await t.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester t, Key key) async {
    await t.ensureVisible(find.byKey(key));
    await t.pumpAndSettle();
    await t.tap(find.byKey(key));
    await t.pumpAndSettle();
  }

  Future<void> approve(WidgetTester t) => tapKey(t, ReviewScreen.approveKey);

  group('Tangkap Foto (US-2.3)', () {
    testWidgets('galeri → OCR pratinjau → unggah → tinjau → setujui', (
      t,
    ) async {
      await openPhoto(t);
      await tapKey(t, CapturePhotoScreen.galleryKey);

      expect(picker.sources, [PhotoSource.gallery]);
      expect(find.byKey(CapturePhotoScreen.previewKey), findsOneWidget);
      expect(find.text('1 tanggal terdeteksi'), findsOneWidget);
      expect(find.text(ocrText), findsOneWidget);

      await tapKey(t, CapturePhotoScreen.submitKey);

      expect(uploader.uploads.single.uid, testUser.uid);
      final call = ai.log.single;
      expect(call.type, 'photo');
      expect(
        call.storagePath,
        'captures/${testUser.uid}/${call.captureId}.jpg',
      );
      expect(call.text, ocrText); // ocrHint
      expect(find.byType(ReviewScreen), findsOneWidget);

      await approve(t);
      final saved = repo.all.values.single;
      expect(saved.title, 'Tugas 2');
      expect(saved.source, TaskSource.photo);
      expect(saved.aiAssisted, isTrue);
    });

    testWidgets('kembali dari tinjau → ekstrak ulang teks tanpa unggah', (
      t,
    ) async {
      await openPhoto(t);
      await tapKey(t, CapturePhotoScreen.cameraKey);
      await tapKey(t, CapturePhotoScreen.submitKey);
      await t.binding.handlePopRoute(); // tombol kembali sistem
      await t.pumpAndSettle();

      await t.enterText(
        find.byKey(CapturePhotoScreen.textKey),
        'TUGAS 2 Basis Data deadline 21 Des',
      );
      await t.pump();
      await tapKey(t, CapturePhotoScreen.submitKey);

      expect(uploader.uploads, hasLength(1));
      expect(ai.log.map((c) => c.type), ['photo', 'photo']);
      expect(ai.log.last.storagePath, isNull); // extractText(kind: photo)
      expect(ai.log.last.captureId, ai.log.first.captureId);
    });

    testWidgets('tidak ada teks terbaca → pesan, tetap bisa dikirim', (
      t,
    ) async {
      ocr.text = '';
      await openPhoto(t);
      await tapKey(t, CapturePhotoScreen.galleryKey);

      expect(find.text(CapturePhotoScreen.emptyMessage), findsOneWidget);
      expect(find.byKey(CapturePhotoScreen.dateCountKey), findsNothing);
      final submit = t.widget<FilledButton>(
        find.byKey(CapturePhotoScreen.submitKey),
      );
      expect(submit.onPressed, isNotNull); // server membaca gambarnya sendiri
    });

    testWidgets('unggah gagal → kartu offline, coba lagi', (t) async {
      uploader.fail = true;
      await openPhoto(t);
      await tapKey(t, CapturePhotoScreen.galleryKey);
      await tapKey(t, CapturePhotoScreen.submitKey);

      expect(find.textContaining('internet'), findsOneWidget);
      expect(ai.log, isEmpty);

      uploader.fail = false;
      await tapKey(t, const Key('capture.retry'));
      expect(find.byType(ReviewScreen), findsOneWidget);
    });

    testWidgets('pilih foto dibatalkan → tetap di pilihan', (t) async {
      picker.next = null;
      await openPhoto(t);
      await tapKey(t, CapturePhotoScreen.galleryKey);
      expect(find.byKey(CapturePhotoScreen.cameraKey), findsOneWidget);
      expect(ocr.calls, 0);
    });
  });

  group('Share ke NOTS (US-2.4)', () {
    const shared = 'Tugas PBO modul 4 dikumpul jumat jam 23.59';

    testWidgets('teks dibagikan → layar share → lanjut → tinjau → setujui', (
      t,
    ) async {
      final share = FakeShareSource();
      await pump(t, share: share);
      share.share(const SharedPayload.text(shared));
      await t.pumpAndSettle();

      expect(find.byType(ShareScreen), findsOneWidget);
      expect(find.text(ShareNotice.text), findsOneWidget);
      expect(find.text(shared), findsOneWidget);
      expect(ai.log, isEmpty); // belum memotong kuota

      await tapKey(t, ShareScreen.continueKey);
      expect(ai.log.single.origin, CaptureOrigin.share);
      expect(ai.log.single.type, 'text');

      await approve(t);
      expect(repo.all.values.single.source, TaskSource.shareText);
    });

    testWidgets('batalkan impor → kembali tanpa menyimpan', (t) async {
      final share = FakeShareSource();
      await pump(t, share: share);
      share.share(const SharedPayload.text(shared));
      await t.pumpAndSettle();

      await tapKey(t, ShareScreen.cancelKey);
      expect(find.byType(ShareScreen), findsNothing);
      expect(repo.all, isEmpty);
      expect(ai.log, isEmpty);
    });

    testWidgets('share sebelum login → login dulu → impor dilanjutkan', (
      t,
    ) async {
      final share = FakeShareSource(const SharedPayload.text(shared));
      await pump(t, auth: FakeAuthRepository(), share: share);

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(ShareScreen), findsNothing);

      await t.tap(find.byKey(WelcomeScreen.consentKey));

      await t.pump();
      await t.tap(find.byKey(WelcomeScreen.googleButtonKey));
      await t.pumpAndSettle();

      expect(find.byType(ShareScreen), findsOneWidget);
      expect(find.text(shared), findsOneWidget);
    });

    testWidgets('gambar dibagikan → alur foto dengan sumber share', (t) async {
      final share = FakeShareSource();
      await pump(t, share: share);
      share.share(SharedPayload.image(fakeJpeg));
      await t.pumpAndSettle();

      expect(find.byType(CapturePhotoScreen), findsOneWidget);
      expect(find.text(ShareNotice.text), findsOneWidget);
      expect(find.text(ocrText), findsOneWidget);
      expect(picker.sources, isEmpty);

      await tapKey(t, CapturePhotoScreen.submitKey);
      expect(ai.log.single.origin, CaptureOrigin.share);
      await approve(t);
      expect(repo.all.values.single.source, TaskSource.shareImage);
    });
  });
}
