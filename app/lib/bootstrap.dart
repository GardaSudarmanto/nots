import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/env/firebase_options.dart';
import 'core/env/flavor.dart';
import 'data/auth/auth_providers.dart';
import 'data/auth/firebase_auth_repository.dart';
import 'data/tasks/firestore_task_repository.dart';
import 'data/tasks/task_providers.dart';

/// Client ID OAuth tipe "Web" dari project Firebase — wajib untuk
/// google_sign_in v7 di Android. Isi via --dart-define.
const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment(flavor);

  await initializeDateFormatting('id_ID');
  await Firebase.initializeApp(options: firebaseOptionsFor(config));

  final auth = FirebaseAuth.instance;
  final firestore = FirebaseFirestore.instance;

  if (config.useEmulator) {
    await auth.useAuthEmulator(AppConfig.emulatorHost, 9099);
    firestore.useFirestoreEmulator(AppConfig.emulatorHost, 8080);
  }
  // Offline-first (FR-25): cache lokal tanpa batas ukuran.
  firestore.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  final googleSignIn = GoogleSignIn.instance;
  if (!config.useEmulator) {
    await googleSignIn.initialize(
      serverClientId: _googleServerClientId.isEmpty
          ? null
          : _googleServerClientId,
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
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
      ],
      child: const NotsApp(),
    ),
  );
}
