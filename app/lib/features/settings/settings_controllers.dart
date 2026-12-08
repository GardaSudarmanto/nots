import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app.dart';
import '../../data/account/account_repository.dart';
import '../../data/account/export_sharer.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/notifications/notification_providers.dart';
import '../../data/prefs/app_prefs.dart';
import '../../data/telemetry/telemetry.dart';

/// Pilihan "statistik & laporan crash anonim" (docs/10 §1, docs/11).
class TelemetryController extends Notifier<bool> {
  @override
  bool build() => ref.read(appPrefsProvider).telemetryEnabled;

  Future<void> set({required bool enabled}) async {
    state = enabled;
    await ref.read(appPrefsProvider).setTelemetryEnabled(enabled: enabled);
    await applyTelemetryChoice(
      ref.read(analyticsSinkProvider),
      ref.read(crashReporterProvider),
      // Emulator tidak pernah mengirim apa pun.
      enabled: enabled && !ref.read(appConfigProvider).useEmulator,
    );
  }
}

final telemetryProvider = NotifierProvider<TelemetryController, bool>(
  TelemetryController.new,
);

/// Status operasi akun yang sedang berjalan (ekspor / hapus).
enum AccountOp { idle, exporting, deleting }

class AccountOpsController extends Notifier<AccountOp> {
  @override
  AccountOp build() => AccountOp.idle;

  /// Mengembalikan pesan error (null = berhasil).
  Future<String?> export() => _run(AccountOp.exporting, () async {
    final export = await ref.read(accountRepositoryProvider).exportData();
    await ref.read(exportSharerProvider)(export);
    unawaited(ref.read(analyticsProvider).dataExported());
  });

  /// US-1.4: hapus di server → batalkan pengingat lokal → tandai cache
  /// lokal untuk dibersihkan → keluar (router kembali ke Selamat Datang).
  Future<String?> deleteAccount() => _run(AccountOp.deleting, () async {
    await ref.read(accountRepositoryProvider).deleteAccount();
    final prefs = ref.read(appPrefsProvider);
    await ref.read(notificationGatewayProvider).cancelAll();
    await prefs.setClearCacheOnStart(value: true);
    await ref.read(authRepositoryProvider).signOut();
  });

  Future<String?> _run(AccountOp op, Future<void> Function() action) async {
    if (state != AccountOp.idle) return null;
    state = op;
    try {
      await action();
      return null;
    } on AccountException catch (e) {
      return e.failure.message;
    } on Object catch (e, st) {
      unawaited(
        ref.read(crashReporterProvider).recordError(e, st, reason: op.name),
      );
      return AccountFailure.unknown.message;
    } finally {
      if (ref.mounted) state = AccountOp.idle;
    }
  }
}

final accountOpsProvider = NotifierProvider<AccountOpsController, AccountOp>(
  AccountOpsController.new,
);
