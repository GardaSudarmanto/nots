import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nots/app.dart';
import 'package:nots/core/env/flavor.dart';
import 'package:nots/data/account/account_repository.dart';
import 'package:nots/data/account/export_sharer.dart';
import 'package:nots/data/auth/auth_providers.dart';
import 'package:nots/data/device/battery.dart';
import 'package:nots/core/utils/clock.dart';
import 'package:nots/data/extraction/extraction_repository.dart';
import 'package:nots/data/media/media.dart';
import 'package:nots/data/media/voice.dart';
import 'package:nots/data/notifications/notification_gateway.dart';
import 'package:nots/data/notifications/notification_providers.dart';
import 'package:nots/data/prefs/app_prefs.dart';
import 'package:nots/data/share/share_intake.dart';
import 'package:nots/data/tasks/task_providers.dart';
import 'package:nots/data/telemetry/telemetry.dart';

import 'fake_account.dart';
import 'fake_auth_repository.dart';
import 'fake_extraction_repository.dart';
import 'fake_media.dart';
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
  FakePhotoPicker? photoPicker,
  FakeOcrService? ocr,
  FakeMediaUploader? uploader,
  FakeShareSource? shareSource,
  FakeVoiceRecorder? voiceRecorder,
  FakeAccountRepository? account,
  FakeAnalyticsSink? analytics,
  FakeCrashReporter? crash,
  BatteryGuide? battery,
  ExportSharer? sharer,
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
        photoPickerProvider.overrideWithValue(photoPicker ?? FakePhotoPicker()),
        ocrServiceProvider.overrideWithValue(ocr ?? FakeOcrService()),
        mediaUploaderProvider.overrideWithValue(
          uploader ?? FakeMediaUploader(),
        ),
        // Isolate `compute` tidak jalan di fake async → kompresor identitas.
        imageCompressorProvider.overrideWithValue((b) async => b),
        shareSourceProvider.overrideWithValue(shareSource),
        voiceRecorderProvider.overrideWithValue(
          voiceRecorder ?? FakeVoiceRecorder(),
        ),
        accountRepositoryProvider.overrideWithValue(
          account ?? FakeAccountRepository(),
        ),
        if (analytics != null)
          analyticsSinkProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(crash ?? FakeCrashReporter()),
        batteryGuideProvider.overrideWithValue(battery ?? FakeBatteryGuide()),
        exportSharerProvider.overrideWithValue(sharer ?? (_) async {}),
      ],
      child: const NotsApp(),
    ),
  );
  await tester.pumpAndSettle();
}
