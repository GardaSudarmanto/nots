// PLACEHOLDER — file ini akan DITIMPA oleh:
//   ../../../../scripts/flutterfire-configure.sh prod
// Selama belum dikonfigurasi, jalankan app dengan --dart-define=USE_EMULATOR=true.
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Firebase untuk flavor "prod" belum dikonfigurasi. '
    'Jalankan scripts/flutterfire-configure.sh prod, '
    'atau pakai --dart-define=USE_EMULATOR=true.',
  );
}
