import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:uuid/uuid.dart';

import '../../domain/extraction.dart';

enum CaptureOrigin { inApp, share }

/// Klien `extractTasks` (docs/07). Dipakai layar Tangkap Teks di Sprint 5.
abstract interface class ExtractionRepository {
  /// Ekstraksi dari teks. [captureId] sama = re-extract (tidak memotong
  /// kuota ≤ 10 menit). Melempar [ExtractionException].
  Future<ExtractionResult> extractText({
    required String captureId,
    required String text,
    required DateTime now,
    CaptureOrigin origin = CaptureOrigin.inApp,
  });

  Future<Quota> quota();
}

/// captureId baru (UUID v4) untuk satu sesi tangkap.
String newCaptureId() => const Uuid().v4();

class FunctionsExtractionRepository implements ExtractionRepository {
  FunctionsExtractionRepository(
    this._functions, {
    Future<String> Function()? timezone,
  }) : _timezone = timezone ?? _deviceTimezone;

  final FirebaseFunctions _functions;
  final Future<String> Function() _timezone;

  /// Server: timeout fungsi 60 dtk; model 20 dtk ×2 percobaan.
  static const _timeout = Duration(seconds: 50);

  static Future<String> _deviceTimezone() async {
    try {
      return (await FlutterTimezone.getLocalTimezone()).identifier;
    } on Object {
      return 'Asia/Jakarta';
    }
  }

  @override
  Future<ExtractionResult> extractText({
    required String captureId,
    required String text,
    required DateTime now,
    CaptureOrigin origin = CaptureOrigin.inApp,
  }) async {
    final data = await _call('extractTasks', {
      'captureId': captureId,
      'type': 'text',
      'origin': origin == CaptureOrigin.share ? 'share' : 'in_app',
      'text': text,
      'clientNow': isoWithOffset(now),
      'timezone': await _timezone(),
    });
    try {
      return parseExtractionResponse(data);
    } on FormatException {
      throw const ExtractionException(ExtractionFailure.unknown);
    }
  }

  @override
  Future<Quota> quota() async => parseQuota(await _call('getQuota', {}));

  Future<Map<Object?, Object?>> _call(
    String name,
    Map<String, Object?> body,
  ) async {
    try {
      final res = await _functions
          .httpsCallable(name, options: HttpsCallableOptions(timeout: _timeout))
          .call<Map<Object?, Object?>>(body);
      return res.data;
    } on FirebaseFunctionsException catch (e) {
      final details = e.details;
      final reason = details is Map ? details['reason'] as String? : null;
      final quota = details is Map && details['quota'] is Map
          ? parseQuota((details['quota'] as Map).cast<Object?, Object?>())
          : null;
      throw ExtractionException(failureFrom(e.code, reason), quota: quota);
    }
  }
}

final extractionRepositoryProvider = Provider<ExtractionRepository>(
  (ref) => throw UnimplementedError(
    'extractionRepositoryProvider belum di-override',
  ),
);
