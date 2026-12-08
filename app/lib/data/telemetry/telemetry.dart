import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tujuan event analitik (Firebase Analytics di produksi, no-op di test &
/// emulator). Parameter hanya metadata — **tidak pernah** isi teks/judul
/// tugas (docs/11, NFR-24).
abstract interface class AnalyticsSink {
  Future<void> log(String name, Map<String, Object> params);
  Future<void> setUserProperty(String name, String? value);
  Future<void> setEnabled({required bool enabled});
}

/// Laporan crash (Crashlytics di produksi).
abstract interface class CrashReporter {
  Future<void> recordError(Object error, StackTrace? stack, {String? reason});
  Future<void> setEnabled({required bool enabled});
}

class NoopAnalyticsSink implements AnalyticsSink {
  const NoopAnalyticsSink({this.debugLog = false});

  /// Emulator/dev: tulis nama event ke konsol agar mudah dicek.
  final bool debugLog;

  @override
  Future<void> log(String name, Map<String, Object> params) async {
    if (debugLog) debugPrint('[analytics] $name $params');
  }

  @override
  Future<void> setUserProperty(String name, String? value) async {}

  @override
  Future<void> setEnabled({required bool enabled}) async {}
}

class DebugCrashReporter implements CrashReporter {
  const DebugCrashReporter();

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
  }) async => debugPrint('[crash] ${reason ?? ''} $error');

  @override
  Future<void> setEnabled({required bool enabled}) async {}
}

/// Jenis tangkapan untuk event (`text/voice/photo/manual`).
enum CaptureType { text, voice, photo, manual }

/// Taksonomi event docs/11 §1. Satu-satunya pintu ke [AnalyticsSink] agar
/// nama & parameter konsisten.
class Analytics {
  const Analytics(this._sink);

  final AnalyticsSink _sink;

  Future<void> _log(String name, [Map<String, Object> params = const {}]) =>
      _sink.log(name, params);

  Future<void> signUp() => _log('sign_up', {'method': 'google'});
  Future<void> login() => _log('login', {'method': 'google'});

  Future<void> notifPermissionResult({required bool granted}) =>
      _log('notif_permission_result', {'granted': granted ? 1 : 0});

  Future<void> captureStarted(CaptureType type, {required bool shared}) => _log(
    'capture_started',
    {'type': type.name, 'origin': shared ? 'share' : 'in_app'},
  );

  Future<void> extractionCompleted(
    CaptureType type, {
    required int proposals,
    required int needsReview,
    required int latencyMs,
  }) => _log('extraction_completed', {
    'type': type.name,
    'n_proposals': proposals,
    'n_needs_review': needsReview,
    'latency_ms': latencyMs,
  });

  Future<void> extractionFailed(CaptureType type, String reason) =>
      _log('extraction_failed', {'type': type.name, 'reason': reason});

  /// [field]: `title` / `course` / `date` / `time`.
  Future<void> reviewFieldEdited(String field) =>
      _log('review_field_edited', {'field': field});

  Future<void> reminderScheduled({
    required String source,
    required bool aiAssisted,
    required int offsets,
    int? secondsSinceCaptureStart,
  }) => _log('reminder_scheduled', {
    'source': source,
    'ai_assisted': aiAssisted ? 1 : 0,
    'n_offsets': offsets,
    'seconds_since_capture_start': ?secondsSinceCaptureStart,
  });

  Future<void> firstReminderScheduled() => _log('first_reminder_scheduled');

  /// [action]: `open` / `snooze` / `done`.
  Future<void> notifAction(String action) =>
      _log('notif_action', {'action': action});

  Future<void> taskCompleted({required bool beforeDue}) =>
      _log('task_completed', {'before_due': beforeDue ? 1 : 0});

  Future<void> quotaExhausted(String plan) =>
      _log('quota_exhausted', {'plan': plan});

  Future<void> dataExported() => _log('data_exported');

  Future<void> setUserProperty(String name, String? value) =>
      _sink.setUserProperty(name, value);
}

final analyticsSinkProvider = Provider<AnalyticsSink>(
  (ref) => const NoopAnalyticsSink(),
);

final analyticsProvider = Provider<Analytics>(
  (ref) => Analytics(ref.watch(analyticsSinkProvider)),
);

final crashReporterProvider = Provider<CrashReporter>(
  (ref) => const DebugCrashReporter(),
);

/// Menyalakan/mematikan analitik + laporan crash (pilihan pengguna di
/// Pengaturan → Privasi).
Future<void> applyTelemetryChoice(
  AnalyticsSink analytics,
  CrashReporter crash, {
  required bool enabled,
}) async {
  await analytics.setEnabled(enabled: enabled);
  await crash.setEnabled(enabled: enabled);
}
