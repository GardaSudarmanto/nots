import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nots/data/auth/auth_repository.dart';
import 'package:nots/data/auth/firebase_auth_repository.dart';

void main() {
  test('kode Google Sign-In dipetakan dengan benar', () {
    expect(
      mapGoogleSignInCode(GoogleSignInExceptionCode.canceled),
      AuthFailureCode.cancelled,
    );
    expect(
      mapGoogleSignInCode(GoogleSignInExceptionCode.interrupted),
      AuthFailureCode.cancelled,
    );
    expect(
      mapGoogleSignInCode(GoogleSignInExceptionCode.clientConfigurationError),
      AuthFailureCode.configuration,
    );
    expect(
      mapGoogleSignInCode(GoogleSignInExceptionCode.unknownError),
      AuthFailureCode.unknown,
    );
  });

  test('kode Firebase Auth dipetakan dengan benar', () {
    expect(
      mapFirebaseAuthCode('network-request-failed'),
      AuthFailureCode.network,
    );
    expect(
      mapFirebaseAuthCode('invalid-credential'),
      AuthFailureCode.configuration,
    );
    expect(mapFirebaseAuthCode('apa-saja'), AuthFailureCode.unknown);
  });

  test('pesan pengguna: dibatalkan = kosong, lainnya berbahasa Indonesia', () {
    expect(const AuthFailure(AuthFailureCode.cancelled).userMessage, isEmpty);
    expect(
      const AuthFailure(AuthFailureCode.unknown).userMessage,
      'Gagal masuk. Coba lagi, ya.',
    );
  });
}
