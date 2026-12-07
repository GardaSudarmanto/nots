import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/env/firebase_init.dart';
import 'core/env/flavor.dart';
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

/// Client ID OAuth tipe "Web" dari project Firebase — wajib untuk
/// google_sign_in v7 di Android. Isi via --dart-define.
const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);

  await initializeDateFormatting('id_ID');
  // Emulator + offline-first (FR-25) diatur di initFirebase — dipakai juga
  // oleh background handler notifikasi.
  final firestore = await initFirebase(config);
  final auth = FirebaseAuth.instance;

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

  final prefs = await SharedAppPrefs.create();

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
            // Ditolak rules / gagal sinkron. Crashlytics menyusul (Sprint 8).
            onWriteError: (e, st) => debugPrint('Task write gagal: $e'),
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
      ],
      child: const NotsApp(),
    ),
  );
}
