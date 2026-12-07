import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferensi kecil yang disimpan di perangkat (bukan di akun).
abstract interface class AppPrefs {
  /// Pre-prompt izin notifikasi sudah pernah ditampilkan (US-1.2).
  bool get notificationPrePromptShown;
  Future<void> markNotificationPrePromptShown();
}

class SharedAppPrefs implements AppPrefs {
  SharedAppPrefs(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static const _kPrePrompt = 'notif_pre_prompt_shown';
  static const keys = {_kPrePrompt};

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
}

final appPrefsProvider = Provider<AppPrefs>(
  (ref) => throw UnimplementedError('appPrefsProvider belum di-override'),
);
