import 'package:firebase_core/firebase_core.dart';

/// Tautan situs NOTS (landing page, kebijakan). Domain belum diputuskan →
/// bawaan = Firebase Hosting project (`<projectId>.web.app`). Ganti dengan
/// `--dart-define=SITE_URL=https://...` setelah domain dibeli.
abstract final class SiteLinks {
  static const _override = String.fromEnvironment('SITE_URL');

  static String get base {
    if (_override.isNotEmpty) return _override;
    try {
      return 'https://${Firebase.app().options.projectId}.web.app';
    } on Object {
      return 'https://nots.invalid'; // test tanpa Firebase
    }
  }

  static Uri get privacy => Uri.parse('$base/privasi');
  static Uri get terms => Uri.parse('$base/syarat');
}
