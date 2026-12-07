// PLACEHOLDER — file ini akan DITIMPA oleh:
//   ../../../../scripts/flutterfire-configure.sh staging
// Selama belum dikonfigurasi, jalankan app dengan --dart-define=USE_EMULATOR=true.
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Firebase untuk flavor "staging" belum dikonfigurasi. '
    'Jalankan scripts/flutterfire-configure.sh staging, '
    'atau pakai --dart-define=USE_EMULATOR=true.',
  );
}
