import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nots/core/router/routes.dart';
import 'package:nots/domain/app_user.dart';

import '../helpers/fake_auth_repository.dart';

void main() {
  const loading = AsyncLoading<AppUser?>();
  const signedOut = AsyncData<AppUser?>(null);
  const signedIn = AsyncData<AppUser?>(testUser);

  group('authRedirect', () {
    test('status belum diketahui → splash', () {
      expect(authRedirect(loading, Routes.reminders), Routes.splash);
      expect(authRedirect(loading, Routes.splash), isNull);
    });

    test('belum masuk → welcome dari halaman mana pun', () {
      expect(authRedirect(signedOut, Routes.reminders), Routes.welcome);
      expect(authRedirect(signedOut, Routes.settings), Routes.welcome);
      expect(authRedirect(signedOut, Routes.splash), Routes.welcome);
      expect(authRedirect(signedOut, Routes.welcome), isNull);
    });

    test('sudah masuk → keluar dari halaman publik', () {
      expect(authRedirect(signedIn, Routes.welcome), Routes.reminders);
      expect(authRedirect(signedIn, Routes.splash), Routes.reminders);
      expect(authRedirect(signedIn, Routes.settings), isNull);
    });

    test('error auth diperlakukan sebagai belum masuk', () {
      final error = AsyncError<AppUser?>(Exception('x'), StackTrace.empty);
      expect(authRedirect(error, Routes.reminders), Routes.welcome);
    });
  });
}
