import 'package:firebase_core/firebase_core.dart';

import 'firebase_options_dev.dart' as dev;
import 'firebase_options_prod.dart' as prod;
import 'firebase_options_staging.dart' as staging;
import 'flavor.dart';

/// Opsi untuk Firebase Emulator Suite. Project ID berawalan `demo-` membuat
/// emulator berjalan sepenuhnya offline tanpa project sungguhan.
///
/// `apiKey` palsu tapi harus berformat kunci Google (`A` + 38 karakter
/// `[A-Za-z0-9_-]`): SDK Android (Firebase Installations, dipakai Functions)
/// menolak format lain dengan "Please set a valid API key", bahkan saat
/// memakai emulator.
const emulatorFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyDemo-NOTS-local-emulator-only-000',
  appId: '1:000000000000:android:0000000000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-nots',
  storageBucket: 'demo-nots.appspot.com',
);

FirebaseOptions firebaseOptionsFor(AppConfig config) {
  if (config.useEmulator) return emulatorFirebaseOptions;
  return switch (config.flavor) {
    Flavor.dev => dev.DefaultFirebaseOptions.currentPlatform,
    Flavor.staging => staging.DefaultFirebaseOptions.currentPlatform,
    Flavor.prod => prod.DefaultFirebaseOptions.currentPlatform,
  };
}
