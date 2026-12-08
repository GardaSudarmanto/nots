import 'dart:async';
import 'dart:ui';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/env/firebase_init.dart';
import 'core/env/flavor.dart';
import 'data/account/account_repository.dart';
import 'data/auth/auth_providers.dart';
import 'data/auth/firebase_auth_repository.dart';
import 'data/extraction/extraction_repository.dart';
import 'data/media/media.dart';
import 'data/media/voice.dart';
import 'data/notifications/background_handler.dart';
import 'data/notifications/local_notification_gateway.dart';
import 'data/notifications/notification_gateway.dart';
import 'data/notifications/notification_providers.dart';
import 'data/prefs/app_prefs.dart';
import 'data/share/share_intake.dart';
import 'data/tasks/firestore_task_repository.dart';
import 'data/tasks/task_providers.dart';
import 'data/telemetry/firebase_telemetry.dart';
import 'data/telemetry/telemetry.dart';

/// Client ID OAuth tipe "Web" dari project Firebase — wajib untuk
/// google_sign_in v7 di Android. Isi via --dart-define.
const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

Future<void> bootstrap(Flavor flavor, {bool emulatorByDefault = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(
    flavor,
    emulatorByDefault: emulatorByDefault,
  );

  await initializeDateFormatting('id_ID');
  final prefs = await SharedAppPrefs.create();
  // Emulator + offline-first (FR-25) diatur di initFirebase — dipakai juga
  // oleh background handler notifikasi.
  final firestore = await initFirebase(
    config,
    clearCache: prefs.clearCacheOnStart,
  );
  if (prefs.clearCacheOnStart) {
    await prefs.setClearCacheOnStart(value: false);
  }
  final auth = FirebaseAuth.instance;

  // Analitik & Crashlytics (docs/11): hanya di project sungguhan, dan hanya
  // bila pengguna tidak mematikannya (Pengaturan → Privasi).
  final AnalyticsSink analyticsSink;
  final CrashReporter crashReporter;
  if (config.useEmulator) {
    analyticsSink = const NoopAnalyticsSink(debugLog: true);
    crashReporter = const DebugCrashReporter();
  } else {
    analyticsSink = FirebaseAnalyticsSink(FirebaseAnalytics.instance);
    final crashlytics = FirebaseCrashlytics.instance;
    crashReporter = CrashlyticsReporter(crashlytics);
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(crashlytics.recordError(error, stack, fatal: true));
      return true;
    };
  }
  await applyTelemetryChoice(
    analyticsSink,
    crashReporter,
    enabled: !config.useEmulator && prefs.telemetryEnabled,
  );

  // App Check (docs/07): callable AI menolak permintaan tanpa token.
  // Emulator tidak memakai App Check (project demo tidak punya kunci).
  if (!config.useEmulator) {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: flavor == Flavor.prod
          ? const AndroidPlayIntegrityProvider()
          // Token debug didaftarkan per perangkat di konsol Firebase.
          : const AndroidDebugProvider(),
      providerApple: flavor == Flavor.prod
          ? const AppleAppAttestProvider()
          : const AppleDebugProvider(),
    );
  }
  final functions = FirebaseFunctions.instanceFor(region: 'asia-southeast2');
  if (config.useEmulator) {
    functions.useFunctionsEmulator(AppConfig.emulatorHost, 5001);
  }
  // Foto tangkapan (Sprint 6): captures/{uid}/{captureId}.jpg.
  final storage = FirebaseStorage.instance;
  if (config.useEmulator) {
    await storage.useStorageEmulator(AppConfig.emulatorHost, 9199);
  }

  final googleSignIn = GoogleSignIn.instance;
  if (!config.useEmulator) {
    await googleSignIn.initialize(
      serverClientId: _googleServerClientId.isEmpty
          ? null
          : _googleServerClientId,
    );
  }

  // Notifikasi lokal (Sprint 3). Ketukan saat app berjalan dialirkan ke
  // ReminderSyncHost; tombol aksi saat app di latar → background handler.
  final notificationTaps = StreamController<NotificationTap>.broadcast();
  final plugin = FlutterLocalNotificationsPlugin();
  await LocalNotificationGateway.initialize(
    plugin,
    onTap: (r) {
      final tap = tapFromResponse(r);
      if (tap != null) notificationTaps.add(tap);
    },
    onBackgroundTap: notificationBackgroundHandler,
  );
  final launch = await plugin.getNotificationAppLaunchDetails();
  final launchResponse = (launch?.didNotificationLaunchApp ?? false)
      ? launch?.notificationResponse
      : null;
  final launchTap = launchResponse == null
      ? null
      : tapFromResponse(launchResponse);

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        appPrefsProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(
          FirebaseAuthRepository(
            auth: auth,
            googleSignIn: googleSignIn,
            supportsEmulatorSignIn: config.useEmulator,
          ),
        ),
        taskRepositoryProvider.overrideWithValue(
          FirestoreTaskRepository(
            firestore,
            // Ditolak rules / gagal sinkron → laporan crash non-fatal.
            onWriteError: (e, st) => unawaited(
              crashReporter.recordError(e, st, reason: 'task_write'),
            ),
          ),
        ),
        extractionRepositoryProvider.overrideWithValue(
          FunctionsExtractionRepository(functions),
        ),
        notificationGatewayProvider.overrideWithValue(
          LocalNotificationGateway(plugin),
        ),
        notificationTapsProvider.overrideWithValue(notificationTaps.stream),
        launchNotificationTapProvider.overrideWithValue(launchTap),
        photoPickerProvider.overrideWithValue(ImagePickerPhotoPicker()),
        ocrServiceProvider.overrideWithValue(MlKitOcrService()),
        mediaUploaderProvider.overrideWithValue(FirebaseMediaUploader(storage)),
        voiceRecorderProvider.overrideWithValue(RecordVoiceRecorder()),
        shareSourceProvider.overrideWithValue(SharingIntentShareSource()),
        accountRepositoryProvider.overrideWithValue(
          FirebaseAccountRepository(firestore, functions),
        ),
        analyticsSinkProvider.overrideWithValue(analyticsSink),
        crashReporterProvider.overrideWithValue(crashReporter),
      ],
      child: const NotsApp(),
    ),
  );
}
