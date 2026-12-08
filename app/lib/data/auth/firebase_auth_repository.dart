import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/app_user.dart';
import 'auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth auth,
    required GoogleSignIn googleSignIn,
    required this.supportsEmulatorSignIn,
  }) : _auth = auth,
       _google = googleSignIn;

  final FirebaseAuth _auth;
  final GoogleSignIn _google;

  @override
  final bool supportsEmulatorSignIn;

  @override
  Stream<AppUser?> authStateChanges() =>
      _auth.authStateChanges().map((u) => u == null ? null : _toAppUser(u));

  @override
  Future<bool> signInWithGoogle() async {
    try {
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          AuthFailureCode.configuration,
          'idToken null — pastikan GOOGLE_SERVER_CLIENT_ID diisi.',
        );
      }
      final cred = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      return cred.additionalUserInfo?.isNewUser ?? false;
    } on GoogleSignInException catch (e) {
      throw AuthFailure(mapGoogleSignInCode(e.code), e.description);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(mapFirebaseAuthCode(e.code), e.message);
    }
  }

  /// Auth Emulator menerima ID token Google palsu (JSON tanpa tanda tangan).
  /// Memungkinkan demo login tanpa project Firebase sungguhan.
  @override
  Future<bool> signInWithEmulatorTestUser() async {
    if (!supportsEmulatorSignIn) {
      throw const AuthFailure(AuthFailureCode.configuration, 'Bukan emulator');
    }
    final fakeIdToken = jsonEncode({
      'sub': 'naya-penguji',
      'email': 'naya@contoh.nots.id',
      'email_verified': true,
      'name': 'Naya Penguji',
    });
    final cred = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: fakeIdToken),
    );
    return cred.additionalUserInfo?.isNewUser ?? false;
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _google.signOut();
    } on Exception {
      // Sesi Google mungkin tidak ada (mis. login emulator) — abaikan.
    }
  }

  static AppUser _toAppUser(User u) => AppUser(
    uid: u.uid,
    displayName: u.displayName,
    email: u.email,
    photoUrl: u.photoURL,
  );
}

AuthFailureCode mapGoogleSignInCode(GoogleSignInExceptionCode code) =>
    switch (code) {
      GoogleSignInExceptionCode.canceled ||
      GoogleSignInExceptionCode.interrupted => AuthFailureCode.cancelled,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        AuthFailureCode.configuration,
      _ => AuthFailureCode.unknown,
    };

AuthFailureCode mapFirebaseAuthCode(String code) => switch (code) {
  'network-request-failed' => AuthFailureCode.network,
  'invalid-credential' ||
  'operation-not-allowed' ||
  'invalid-api-key' => AuthFailureCode.configuration,
  _ => AuthFailureCode.unknown,
};
