// Titik masuk default (`flutter run` polos): flavor dev (lihat
// `default-flavor` di pubspec.yaml) + Firebase Emulator, kecuali
// `--dart-define=USE_EMULATOR=false`.
import 'bootstrap.dart';
import 'core/env/flavor.dart';

Future<void> main() => bootstrap(Flavor.dev, emulatorByDefault: true);
