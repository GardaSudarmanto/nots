import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/data/account/account_repository.dart';
import 'package:nots/domain/consent.dart';
import 'package:nots/features/capture/capture_text_screen.dart';
import 'package:nots/features/capture/review_screen.dart';
import 'package:nots/features/create/create_screen.dart';
import 'package:nots/features/onboarding/welcome_screen.dart';
import 'package:nots/features/privacy/consent_host.dart';
import 'package:nots/features/settings/battery_guide_screen.dart';
import 'package:nots/features/settings/delete_account_dialogs.dart';
import 'package:nots/features/settings/settings_screen.dart';

import '../helpers/fake_account.dart';
import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_extraction_repository.dart';
import '../helpers/fake_notification_gateway.dart';
import '../helpers/fake_task_repository.dart';
import '../helpers/pump_app.dart';

/// Sprint 8 — US-1.3, US-1.4, FR-44, persetujuan privasi, analitik.
void main() {
  late FakeAuthRepository auth;
  late FakeAccountRepository account;
  late FakeNotificationGateway notifications;
  late FakeAppPrefs prefs;
  late FakeAnalyticsSink analytics;

  setUp(() {
    auth = FakeAuthRepository(initialUser: testUser);
    account = FakeAccountRepository();
    notifications = FakeNotificationGateway();
    prefs = FakeAppPrefs();
    analytics = FakeAnalyticsSink();
  });

  Future<void> openSettings(
    WidgetTester t, {
    FakeBatteryGuide? battery,
    List<DataExport>? shared,
  }) async {
    await pumpNotsApp(
      t,
      auth: auth,
      account: account,
      notifications: notifications,
      prefs: prefs,
      analytics: analytics,
      battery: battery,
      sharer: (e) async => shared?.add(e),
    );
    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
  }

  /// ListView membangun anak secara malas → gulir sampai widget dibuat.
  Future<void> tapVisible(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  group('Hapus akun (US-1.4)', () {
    testWidgets('dua konfirmasi → server, pengingat dibatalkan, keluar', (
      t,
    ) async {
      await openSettings(t);
      await tapVisible(t, find.byKey(SettingsScreen.deleteKey));
      expect(find.text('Hapus akun NOTS?'), findsOneWidget);

      await t.tap(find.byKey(DeleteAccountKeys.continueButton));
      await t.pumpAndSettle();
      FilledButton confirm() =>
          t.widget<FilledButton>(find.byKey(DeleteAccountKeys.confirmButton));
      expect(confirm().onPressed, isNull, reason: 'belum mengetik HAPUS');

      await t.enterText(find.byKey(DeleteAccountKeys.confirmField), 'hapus');
      await t.pump();
      expect(confirm().onPressed, isNull, reason: 'harus huruf besar');

      await t.enterText(find.byKey(DeleteAccountKeys.confirmField), 'HAPUS');
      await t.pump();
      await t.tap(find.byKey(DeleteAccountKeys.confirmButton));
      await t.pumpAndSettle();

      expect(account.deleteCalls, 1);
      expect(notifications.scheduled, isEmpty);
      expect(prefs.clearCacheOnStart, isTrue);
      expect(auth.signOutCalls, 1);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('Akun dan semua datamu sudah dihapus.'), findsOneWidget);
    });

    testWidgets('Batal di konfirmasi pertama → tidak ada yang dihapus', (
      t,
    ) async {
      await openSettings(t);
      await tapVisible(t, find.byKey(SettingsScreen.deleteKey));
      await t.tap(find.text('Batal'));
      await t.pumpAndSettle();
      expect(account.deleteCalls, 0);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('gagal (offline) → pesan, tetap masuk', (t) async {
      account.failWith = AccountFailure.offline;
      await openSettings(t);
      await tapVisible(t, find.byKey(SettingsScreen.deleteKey));
      await t.tap(find.byKey(DeleteAccountKeys.continueButton));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(DeleteAccountKeys.confirmField), 'HAPUS');
      await t.pump();
      await t.tap(find.byKey(DeleteAccountKeys.confirmButton));
      await t.pumpAndSettle();

      expect(find.text(AccountFailure.offline.message), findsOneWidget);
      expect(auth.signOutCalls, 0);
      expect(prefs.clearCacheOnStart, isFalse);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });

  testWidgets('Ekspor data → file dibagikan + event', (t) async {
    final shared = <DataExport>[];
    await openSettings(t, shared: shared);
    await tapVisible(t, find.byKey(SettingsScreen.exportKey));
    expect(account.exportCalls, 1);
    expect(shared.single.fileName, 'nots-data-2026-12-07.json');
    expect(analytics.names, contains('data_exported'));
  });

  group('Panduan baterai (US-1.3)', () {
    testWidgets('Xiaomi dibatasi → peringatan, langkah merek, tombol', (
      t,
    ) async {
      final battery = FakeBatteryGuide();
      await openSettings(t, battery: battery);
      expect(
        find.textContaining('HP Xiaomi / Redmi / POCO bisa mematikan'),
        findsOneWidget,
      );
      await tapVisible(t, find.byKey(SettingsScreen.batteryKey));
      expect(find.byType(BatteryGuideScreen), findsOneWidget);
      expect(find.textContaining('Mulai otomatis'), findsWidgets);
      expect(
        find.text('Optimasi baterai: NOTS masih dibatasi'),
        findsOneWidget,
      );

      await tapVisible(t, find.byKey(BatteryGuideScreen.batteryButtonKey));
      await tapVisible(t, find.byKey(BatteryGuideScreen.autostartButtonKey));
      expect(battery.batteryOpened, 1);
      expect(battery.autostartOpened, 1);
    });

    testWidgets('Samsung tanpa tombol Mulai otomatis; Pixel = panduan umum', (
      t,
    ) async {
      final battery = FakeBatteryGuide(brand: 'samsung');
      await openSettings(t, battery: battery);
      await tapVisible(t, find.byKey(SettingsScreen.batteryKey));
      expect(find.textContaining('Aplikasi tidur'), findsOneWidget);
      expect(find.byKey(BatteryGuideScreen.autostartButtonKey), findsNothing);
    });
  });

  group('Privasi', () {
    testWidgets('matikan statistik → analitik & crash dimatikan', (t) async {
      final crash = FakeCrashReporter();
      await pumpNotsApp(
        t,
        auth: auth,
        account: account,
        prefs: prefs,
        analytics: analytics,
        crash: crash,
      );
      await t.tap(find.text('Pengaturan'));
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(SettingsScreen.telemetryKey));
      expect(prefs.telemetryEnabled, isFalse);
      expect(analytics.enabled, isFalse);
      expect(crash.enabled, isFalse);
    });

    testWidgets('izin perbaikan AI tersimpan ke consents', (t) async {
      await openSettings(t);
      await tapVisible(t, find.byKey(SettingsScreen.aiImprovementKey));
      expect(account.current?.aiImprovement, isTrue);
    });
  });

  group('Persetujuan kebijakan (docs/10 §2)', () {
    testWidgets('tombol masuk nonaktif sampai dicentang; tersimpan + event', (
      t,
    ) async {
      final signedOut = FakeAuthRepository()..nextIsNewUser = true;
      final fresh = FakeAppPrefs(acceptedPrivacyVersion: null);
      await pumpNotsApp(
        t,
        auth: signedOut,
        account: account,
        prefs: fresh,
        analytics: analytics,
      );
      FilledButton google() =>
          t.widget<FilledButton>(find.byKey(WelcomeScreen.googleButtonKey));
      expect(google().onPressed, isNull);

      await t.tap(find.byKey(WelcomeScreen.consentKey));
      await t.pump();
      expect(google().onPressed, isNotNull);
      await t.tap(find.byKey(WelcomeScreen.googleButtonKey));
      await t.pumpAndSettle();

      expect(fresh.acceptedPrivacyVersion, kPrivacyVersion);
      expect(analytics.names, contains('sign_up'));
    });

    testWidgets('profil belum punya persetujuan → disalin otomatis', (t) async {
      account = FakeAccountRepository(consents: const Consents());
      await pumpNotsApp(t, auth: auth, account: account, prefs: prefs);
      expect(account.accepted, [testUser.uid]);
      expect(find.byKey(ConsentHost.agreeKey), findsNothing);
    });

    testWidgets('akun lama tanpa persetujuan → dialog; Setuju menyimpan', (
      t,
    ) async {
      account = FakeAccountRepository(
        consents: const Consents(privacyVersion: '2026-01'),
      );
      final old = FakeAppPrefs(acceptedPrivacyVersion: null);
      await pumpNotsApp(t, auth: auth, account: account, prefs: old);
      expect(find.text('Kebijakan Privasi NOTS'), findsOneWidget);

      await t.tap(find.byKey(ConsentHost.agreeKey));
      await t.pumpAndSettle();
      expect(account.accepted, [testUser.uid]);
      expect(old.acceptedPrivacyVersion, kPrivacyVersion);
      expect(find.text('Kebijakan Privasi NOTS'), findsNothing);
    });

    testWidgets('dialog persetujuan: Keluar → kembali ke Selamat Datang', (
      t,
    ) async {
      account = FakeAccountRepository(consents: const Consents());
      await pumpNotsApp(
        t,
        auth: auth,
        account: account,
        prefs: FakeAppPrefs(acceptedPrivacyVersion: null),
      );
      await t.tap(find.byKey(ConsentHost.signOutKey));
      await t.pumpAndSettle();
      expect(account.accepted, isEmpty);
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });
  });

  testWidgets('analitik alur Tangkap → Setujui (docs/11)', (t) async {
    final ai = FakeExtractionRepository(
      proposals: [
        proposal(
          id: '0',
          title: 'Laporan',
          course: 'Fisika',
          dueAt: DateTime(2026, 12, 10, 23, 59),
        ),
      ],
    );
    await pumpNotsApp(
      t,
      auth: auth,
      account: account,
      prefs: prefs,
      analytics: analytics,
      extraction: ai,
      tasks: FakeTaskRepository(),
      notifications: notifications,
      now: DateTime(2026, 12, 7, 8),
    );
    await t.tap(find.text('Buat'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(CreateScreen.textKey));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(CaptureTextScreen.textKey),
      'Laporan Fisika dikumpulkan Kamis 10 Des jam 23.59',
    );
    await t.pump();
    await tapVisible(t, find.byKey(CaptureTextScreen.submitKey));
    expect(find.byType(ReviewScreen), findsOneWidget);
    await tapVisible(t, find.byKey(ReviewScreen.approveKey));

    expect(
      analytics.names,
      containsAllInOrder([
        'capture_started',
        'extraction_completed',
        'reminder_scheduled',
        'first_reminder_scheduled',
      ]),
    );
    expect(analytics.last('capture_started'), {
      'type': 'text',
      'origin': 'in_app',
    });
    expect(analytics.last('extraction_completed')['n_proposals'], 1);
    expect(analytics.last('reminder_scheduled')['ai_assisted'], 1);
    expect(prefs.firstReminderLogged, isTrue);
    // Isi tugas tidak pernah ikut terkirim (NFR-24).
    final all = analytics.events.expand((e) => e.$2.values).join(' ');
    expect(all, isNot(contains('Laporan')));
    expect(all, isNot(contains('Fisika')));
  });
}
