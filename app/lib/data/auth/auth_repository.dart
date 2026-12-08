import '../../domain/app_user.dart';

enum AuthFailureCode {
  /// Pengguna menutup dialog Google — bukan error, jangan tampilkan pesan.
  cancelled,
  network,

  /// Salah konfigurasi (SHA-1, client ID, dll.). Hanya terjadi di dev.
  configuration,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, [this.debugMessage]);

  final AuthFailureCode code;
  final String? debugMessage;

  /// Teks untuk pengguna (dok 08 §4: santai-sopan, tanpa jargon).
  String get userMessage => switch (code) {
    AuthFailureCode.cancelled => '',
    AuthFailureCode.network =>
      'Koneksi internet bermasalah. Coba lagi sebentar, ya.',
    AuthFailureCode.configuration ||
    AuthFailureCode.unknown => 'Gagal masuk. Coba lagi, ya.',
  };

  @override
  String toString() => 'AuthFailure($code, $debugMessage)';
}

/// Kontrak autentikasi (US-1.1). Implementasi: [FirebaseAuthRepository].
abstract interface class AuthRepository {
  /// Memancarkan pengguna saat ini, `null` bila belum masuk.
  Stream<AppUser?> authStateChanges();

  /// Melempar [AuthFailure] bila gagal atau dibatalkan. Mengembalikan true
  /// bila akun baru dibuat (event `sign_up` vs `login`).
  Future<bool> signInWithGoogle();

  /// Hanya tersedia saat memakai Firebase Emulator (dev).
  bool get supportsEmulatorSignIn;

  Future<bool> signInWithEmulatorTestUser();

  Future<void> signOut();
}
