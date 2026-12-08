import 'dart:async';

import 'package:nots/data/account/account_repository.dart';
import 'package:nots/data/device/battery.dart';
import 'package:nots/data/telemetry/telemetry.dart';
import 'package:nots/domain/consent.dart';

/// Akun di memori. Bawaan: kebijakan versi sekarang sudah disetujui.
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({Consents? consents, this.failWith})
    : _consents =
          consents ??
          Consents(privacyVersion: kPrivacyVersion, acceptedAt: DateTime(2026));

  Consents? _consents;
  final _changes = StreamController<Consents?>.broadcast();

  /// Bila diisi, deleteAccount/exportData melempar kegagalan ini.
  AccountFailure? failWith;

  int deleteCalls = 0;
  int exportCalls = 0;
  final accepted = <String>[];

  Consents? get current => _consents;

  void _emit(Consents? c) {
    _consents = c;
    _changes.add(c);
  }

  @override
  Stream<Consents?> consents(String uid) async* {
    yield _consents;
    yield* _changes.stream;
  }

  @override
  Future<void> acceptPrivacy(String uid, {required DateTime at}) async {
    accepted.add(uid);
    _emit(
      Consents(
        privacyVersion: kPrivacyVersion,
        acceptedAt: at,
        aiImprovement: _consents?.aiImprovement ?? false,
      ),
    );
  }

  @override
  Future<void> setAiImprovement(String uid, {required bool enabled}) async =>
      _emit(
        Consents(
          privacyVersion: _consents?.privacyVersion,
          acceptedAt: _consents?.acceptedAt,
          aiImprovement: enabled,
        ),
      );

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (failWith != null) throw AccountException(failWith!);
  }

  @override
  Future<DataExport> exportData() async {
    exportCalls++;
    if (failWith != null) throw AccountException(failWith!);
    return const DataExport(
      fileName: 'nots-data-2026-12-07.json',
      json: '{"format":"nots-export"}',
    );
  }
}

/// Mencatat event analitik untuk diperiksa test.
class FakeAnalyticsSink implements AnalyticsSink {
  final events = <(String, Map<String, Object>)>[];
  bool enabled = true;

  Iterable<String> get names => events.map((e) => e.$1);

  Map<String, Object> last(String name) =>
      events.lastWhere((e) => e.$1 == name).$2;

  @override
  Future<void> log(String name, Map<String, Object> params) async =>
      events.add((name, params));

  @override
  Future<void> setUserProperty(String name, String? value) async {}

  @override
  Future<void> setEnabled({required bool enabled}) async =>
      this.enabled = enabled;
}

class FakeCrashReporter implements CrashReporter {
  final errors = <Object>[];
  bool enabled = true;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
  }) async => errors.add(error);

  @override
  Future<void> setEnabled({required bool enabled}) async =>
      this.enabled = enabled;
}

class FakeBatteryGuide implements BatteryGuide {
  FakeBatteryGuide({this.brand = 'xiaomi', this.unrestricted = false});

  String brand;
  bool unrestricted;
  int batteryOpened = 0;
  int autostartOpened = 0;

  @override
  Future<String> manufacturer() async => brand;

  @override
  Future<bool> isIgnoringOptimizations() async => unrestricted;

  @override
  Future<bool> openBatterySettings() async {
    batteryOpened++;
    return true;
  }

  @override
  Future<bool> openAutostartSettings() async {
    autostartOpened++;
    return true;
  }
}
