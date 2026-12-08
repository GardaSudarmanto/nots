import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_user.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const reminders = '/reminders';
  static const create = '/create';
  static const settings = '/settings';

  // Layar penuh di luar bottom nav.
  static const newTask = '/tasks/new';
  static const captureText = '/capture/text';
  static const captureReview = '/capture/review';
  static const capturePhoto = '/capture/photo';
  static const captureVoice = '/capture/voice';
  static const search = '/search';
  static const share = '/share';
  static const batteryGuide = '/settings/battery';
  static String taskDetail(String id) => '/tasks/$id';
  static String editTask(String id) => '/tasks/$id/edit';
}

/// Aturan redirect berbasis status login. Fungsi murni agar mudah dites.
///
/// - Status belum diketahui → splash.
/// - Belum masuk → welcome.
/// - Sudah masuk tapi di splash/welcome → reminders.
String? authRedirect(AsyncValue<AppUser?> auth, String location) {
  if (auth.isLoading && !auth.hasValue) {
    return location == Routes.splash ? null : Routes.splash;
  }
  final signedIn = auth.valueOrNull != null;
  final onPublicPage = location == Routes.splash || location == Routes.welcome;

  if (!signedIn) return location == Routes.welcome ? null : Routes.welcome;
  if (onPublicPage) return Routes.reminders;
  return null;
}

extension<T> on AsyncValue<T> {
  T? get valueOrNull => hasValue ? value : null;
}
