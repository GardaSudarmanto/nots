import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_user.dart';
import 'auth_repository.dart';

/// Di-override di `bootstrap.dart` (Firebase) dan di test (fake).
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError('authRepositoryProvider belum di-override'),
);

final authStateProvider = StreamProvider<AppUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);
