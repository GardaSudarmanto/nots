/// Lingkungan aplikasi. Lihat docs/04-arsitektur.md §6.
enum Flavor {
  dev,
  staging,
  prod;

  String get appName => switch (this) {
    Flavor.dev => 'NOTS Dev',
    Flavor.staging => 'NOTS Beta',
    Flavor.prod => 'NOTS',
  };

  bool get showDebugBanner => this == Flavor.dev;
}

/// Konfigurasi yang ditentukan saat build/run.
class AppConfig {
  const AppConfig({required this.flavor, required this.useEmulator});

  /// `--dart-define=USE_EMULATOR=true` menghubungkan app ke Firebase Emulator
  /// Suite lokal (project `demo-nots`), tanpa butuh project Firebase sungguhan.
  ///
  /// [emulatorByDefault]: dipakai bila `USE_EMULATOR` tidak diisi sama sekali
  /// (titik masuk `flutter run` polos → emulator).
  factory AppConfig.fromEnvironment(
    Flavor flavor, {
    bool emulatorByDefault = false,
  }) => AppConfig(
    flavor: flavor,
    useEmulator: const bool.hasEnvironment('USE_EMULATOR')
        ? const bool.fromEnvironment('USE_EMULATOR')
        : emulatorByDefault,
  );

  final Flavor flavor;
  final bool useEmulator;

  /// Region sesuai NFR-26 (Jakarta).
  static const functionsRegion = 'asia-southeast2';

  /// Host emulator dari sudut pandang emulator Android (10.0.2.2 = localhost
  /// mesin pengembang). Ubah via `--dart-define=EMULATOR_HOST=...` untuk HP fisik.
  static const emulatorHost = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );
}
