import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nots/app.dart';
import 'package:nots/core/env/flavor.dart';
import 'package:nots/data/auth/auth_providers.dart';
import 'package:nots/features/reminders/reminders_screen.dart';

import 'fake_auth_repository.dart';

/// Memompa seluruh app (router + tema) dengan dependensi palsu.
Future<void> pumpNotsApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  DateTime? now,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(flavor: Flavor.dev, useEmulator: false),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        clockProvider.overrideWithValue(() => now ?? DateTime(2026, 12, 7, 8)),
      ],
      child: const NotsApp(),
    ),
  );
  await tester.pumpAndSettle();
}
