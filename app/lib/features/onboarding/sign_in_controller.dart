import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth/auth_providers.dart';
import '../../data/auth/auth_repository.dart';
import '../../data/prefs/app_prefs.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/consent.dart';

/// Status tombol masuk di layar Selamat Datang (US-1.1).
/// Navigasi setelah berhasil ditangani router (redirect), bukan di sini.
class SignInController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signInWithGoogle() =>
      _run(() => ref.read(authRepositoryProvider).signInWithGoogle());

  Future<void> signInWithEmulatorTestUser() =>
      _run(() => ref.read(authRepositoryProvider).signInWithEmulatorTestUser());

  Future<void> _run(Future<bool> Function() action) async {
    state = const AsyncLoading();
    // Tombol masuk hanya aktif setelah kotak persetujuan dicentang; disimpan
    // dulu di perangkat, disalin ke profil oleh ConsentHost (docs/10 §2).
    await ref.read(appPrefsProvider).setAcceptedPrivacyVersion(kPrivacyVersion);
    try {
      final isNew = await action();
      final analytics = ref.read(analyticsProvider);
      unawaited(isNew ? analytics.signUp() : analytics.login());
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
