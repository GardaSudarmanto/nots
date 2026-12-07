import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/app.dart';
import 'package:nots/core/env/flavor.dart';
import 'package:nots/data/auth/auth_providers.dart';
import 'package:nots/core/utils/clock.dart';
import 'package:nots/data/extraction/extraction_repository.dart';
import 'package:nots/data/notifications/notification_gateway.dart';
import 'package:nots/data/notifications/notification_providers.dart';
import 'package:nots/data/prefs/app_prefs.dart';
import 'package:nots/data/tasks/task_providers.dart';

import 'fake_auth_repository.dart';
import 'fake_extraction_repository.dart';
import 'fake_notification_gateway.dart';
import 'fake_task_repository.dart';

/// Memompa seluruh app (router + tema) dengan dependensi palsu.
Future<void> pumpNotsApp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  FakeTaskRepository? tasks,
  DateTime? now,
  FakeNotificationGateway? notifications,
  FakeAppPrefs? prefs,
  Stream<NotificationTap>? taps,
  NotificationTap? launchTap,
  FakeExtractionRepository? extraction,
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
        notificationGatewayProvider.overrideWithValue(
          notifications ?? FakeNotificationGateway(),
        ),
        appPrefsProvider.overrideWithValue(prefs ?? FakeAppPrefs()),
        extractionRepositoryProvider.overrideWithValue(
          extraction ?? FakeExtractionRepository(),
        ),
        if (taps != null) notificationTapsProvider.overrideWithValue(taps),
        launchNotificationTapProvider.overrideWithValue(launchTap),
      ],
      child: const NotsApp(),
    ),
  );
  await tester.pumpAndSettle();
}
