// Titik masuk default (`flutter run` tanpa -t) = flavor dev.
import 'bootstrap.dart';
import 'core/env/flavor.dart';

Future<void> main() => bootstrap(Flavor.dev);
