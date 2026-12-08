import 'dart:async';

import 'package:nots/data/auth/auth_repository.dart';
import 'package:nots/domain/app_user.dart';

const testUser = AppUser(
  uid: 'u1',
  displayName: 'Naya Putri',
  email: 'naya@contoh.nots.id',
);

/// Fake in-memory untuk test widget & controller.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    AppUser? initialUser,
    this.supportsEmulatorSignIn = false,
  }) : _current = initialUser;

  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _current;

  /// Bila diisi, [signInWithGoogle] melempar error ini.
  AuthFailure? nextFailure;
  int signInCalls = 0;
  int signOutCalls = 0;

  @override
  final bool supportsEmulatorSignIn;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  /// Nilai kembalian sign-in berikutnya (akun baru?).
  bool nextIsNewUser = false;

  @override
  Future<bool> signInWithGoogle() async {
    signInCalls++;
    final failure = nextFailure;
    if (failure != null) throw failure;
    _emit(testUser);
    return nextIsNewUser;
  }

  @override
  Future<bool> signInWithEmulatorTestUser() async {
    _emit(testUser);
    return nextIsNewUser;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _emit(null);
  }

  void _emit(AppUser? u) {
    _current = u;
    _controller.add(u);
  }
}
