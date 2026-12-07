import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/app.dart';
import 'package:nots/core/env/flavor.dart';
import 'package:nots/data/auth/auth_providers.dart';
import 'package:nots/core/utils/clock.dart';
import 'package:nots/data/tasks/task_providers.dart';

import 'fake_auth_repository.dart';
import 'fake_task_repository.dart';

/// Memompa seluruh app (router + tema) dengan dependensi palsu.
Future<void> pumpNotsApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeTaskRepository? tasks,
  DateTime? now,
}) async {
  await tester.runAsync(() => initializeDateFormatting('id_ID'));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(flavor: Flavor.dev, useEmulator: false),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        taskRepositoryProvider.overrideWithValue(tasks ?? FakeTaskRepository()),
        clockProvider.overrideWithValue(() => now ?? DateTime(2026, 12, 7, 8)),
      ],
      child: const NotsApp(),
    ),
  );
  await tester.pumpAndSettle();
}
