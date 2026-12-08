import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferensi kecil yang disimpan di perangkat (bukan di akun).
abstract interface class AppPrefs {
  /// Pre-prompt izin notifikasi sudah pernah ditampilkan (US-1.2).
  bool get notificationPrePromptShown;
  Future<void> markNotificationPrePromptShown();

  /// Versi kebijakan yang dicentang di layar Selamat Datang — disalin ke
  /// `users/{uid}.consents` setelah profil dibuat backend.
  String? get acceptedPrivacyVersion;
  Future<void> setAcceptedPrivacyVersion(String version);

  /// Analitik & laporan crash anonim (Pengaturan → Privasi). Bawaan: aktif.
  bool get telemetryEnabled;
  Future<void> setTelemetryEnabled({required bool enabled});

  /// Event `first_reminder_scheduled` sudah dikirim dari perangkat ini.
  bool get firstReminderLogged;
  Future<void> markFirstReminderLogged();

  /// Akun baru saja dihapus → cache Firestore lokal dikosongkan saat app
  /// dibuka berikutnya (cache hanya bisa dibersihkan sebelum dipakai).
  bool get clearCacheOnStart;
  Future<void> setClearCacheOnStart({required bool value});
}

class SharedAppPrefs implements AppPrefs {
  SharedAppPrefs(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const _kPrePrompt = 'notif_pre_prompt_shown';
  static const _kPrivacy = 'accepted_privacy_version';
  static const _kTelemetry = 'telemetry_enabled';
  static const _kFirstReminder = 'first_reminder_logged';
  static const _kClearCache = 'clear_cache_on_start';
  static const keys = {
    _kPrePrompt,
    _kPrivacy,
    _kTelemetry,
    _kFirstReminder,
    _kClearCache,
  };

  static Future<SharedAppPrefs> create() async => SharedAppPrefs(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(allowList: keys),
    ),
  );

  @override
  bool get notificationPrePromptShown => _prefs.getBool(_kPrePrompt) ?? false;

  @override
  Future<void> markNotificationPrePromptShown() =>
      _prefs.setBool(_kPrePrompt, true);

  @override
  String? get acceptedPrivacyVersion => _prefs.getString(_kPrivacy);

  @override
  Future<void> setAcceptedPrivacyVersion(String version) =>
      _prefs.setString(_kPrivacy, version);

  @override
  bool get telemetryEnabled => _prefs.getBool(_kTelemetry) ?? true;

  @override
  Future<void> setTelemetryEnabled({required bool enabled}) =>
      _prefs.setBool(_kTelemetry, enabled);

  @override
  bool get firstReminderLogged => _prefs.getBool(_kFirstReminder) ?? false;

  @override
  Future<void> markFirstReminderLogged() =>
      _prefs.setBool(_kFirstReminder, true);

  @override
  bool get clearCacheOnStart => _prefs.getBool(_kClearCache) ?? false;

  @override
  Future<void> setClearCacheOnStart({required bool value}) =>
      _prefs.setBool(_kClearCache, value);
}

final appPrefsProvider = Provider<AppPrefs>(
  (ref) => throw UnimplementedError('appPrefsProvider belum di-override'),
);
