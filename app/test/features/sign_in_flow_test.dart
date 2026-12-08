import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nots/data/auth/auth_repository.dart';
import 'package:nots/features/onboarding/welcome_screen.dart';
import 'package:nots/features/settings/settings_screen.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

/// US-1.1 — kriteria terima (docs/02-user-stories.md).
void main() {
  testWidgets('belum masuk → tampil Selamat Datang dengan slogan', (t) async {
    await pumpNotsApp(t, auth: FakeAuthRepository());

    expect(find.text('Kuliah jalan.\nTenggat aman.'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    for (final step in ['Tangkap', 'Konfirmasi', 'Diingatkan']) {
      expect(
        find.textContaining(step, findRichText: true),
        findsOneWidget,
        reason: '3 langkah tampil',
      );
    }
    expect(find.byKey(WelcomeScreen.emulatorButtonKey), findsNothing);
  });

  testWidgets(
    'masuk berhasil → Daftar Pengingat dengan sapaan & state kosong',
    (t) async {
      final auth = FakeAuthRepository();
      await pumpNotsApp(t, auth: auth, now: DateTime(2026, 12, 7, 8));

      await t.tap(find.byKey(WelcomeScreen.consentKey));

      await t.pump();
      await t.tap(find.byKey(WelcomeScreen.googleButtonKey));
      await t.pumpAndSettle();

      expect(auth.signInCalls, 1);
      expect(find.text('Pagi, Naya.'), findsOneWidget);
      expect(find.text('Belum ada tugas.'), findsOneWidget);
      for (final label in ['Hari ini', 'Besok', '7 hari', 'Semua']) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
      }
      expect(find.text('Pengaturan'), findsOneWidget, reason: 'bottom nav');
    },
  );

  testWidgets(
    'dialog Google ditutup → tetap di Selamat Datang tanpa pesan error',
    (t) async {
      final auth = FakeAuthRepository()
        ..nextFailure = const AuthFailure(AuthFailureCode.cancelled);
      await pumpNotsApp(t, auth: auth);

      await t.tap(find.byKey(WelcomeScreen.consentKey));

      await t.pump();
      await t.tap(find.byKey(WelcomeScreen.googleButtonKey));
      await t.pumpAndSettle();

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('gagal jaringan → snackbar ramah', (t) async {
    final auth = FakeAuthRepository()
      ..nextFailure = const AuthFailure(AuthFailureCode.network);
    await pumpNotsApp(t, auth: auth);

    await t.tap(find.byKey(WelcomeScreen.consentKey));

    await t.pump();
    await t.tap(find.byKey(WelcomeScreen.googleButtonKey));
    await t.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(
      find.text('Koneksi internet bermasalah. Coba lagi sebentar, ya.'),
      findsOneWidget,
    );
  });

  testWidgets('sesi tersimpan → langsung ke Daftar Pengingat', (t) async {
    await pumpNotsApp(t, auth: FakeAuthRepository(initialUser: testUser));

    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.text('Belum ada tugas.'), findsOneWidget);
  });

  testWidgets('keluar dari Pengaturan → kembali ke Selamat Datang', (t) async {
    final auth = FakeAuthRepository(initialUser: testUser);
    await pumpNotsApp(t, auth: auth);

    await t.tap(find.text('Pengaturan'));
    await t.pumpAndSettle();
    expect(find.text('naya@contoh.nots.id'), findsOneWidget);

    await t.scrollUntilVisible(
      find.byKey(SettingsScreen.signOutKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.byKey(SettingsScreen.signOutKey));
    await t.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('mode emulator menampilkan tombol penguji', (t) async {
    final auth = FakeAuthRepository(supportsEmulatorSignIn: true);
    await pumpNotsApp(t, auth: auth);

    await t.tap(find.byKey(WelcomeScreen.consentKey));

    await t.pump();
    await t.tap(find.byKey(WelcomeScreen.emulatorButtonKey));
    await t.pumpAndSettle();

    expect(find.text('Belum ada tugas.'), findsOneWidget);
  });
}
