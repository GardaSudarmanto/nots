import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth/auth_providers.dart';
import '../../data/auth/auth_repository.dart';

/// Status tombol masuk di layar Selamat Datang (US-1.1).
/// Navigasi setelah berhasil ditangani router (redirect), bukan di sini.
class SignInController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signInWithGoogle() =>
      _run(() => ref.read(authRepositoryProvider).signInWithGoogle());

  Future<void> signInWithEmulatorTestUser() =>
      _run(() => ref.read(authRepositoryProvider).signInWithEmulatorTestUser());

  Future<void> _run(Future<void> Function() action) async {
    state = const AsyncLoading();
    try {
      await action();
      if (ref.mounted) state = const AsyncData(null);
    } on AuthFailure catch (e, st) {
      if (!ref.mounted) return;
      // Dibatalkan pengguna: kembali diam ke kondisi awal (kriteria US-1.1).
      state = e.code == AuthFailureCode.cancelled
          ? const AsyncData(null)
          : AsyncError(e, st);
    } on Exception catch (e, st) {
      if (ref.mounted) {
        state = AsyncError(AuthFailure(AuthFailureCode.unknown, '$e'), st);
      }
    }
  }
}

final signInControllerProvider = AsyncNotifierProvider<SignInController, void>(
  SignInController.new,
);
