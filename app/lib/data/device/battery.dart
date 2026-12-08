import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Akses pengaturan baterai Android (US-1.3). Tanpa izin
/// `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` — izin itu dibatasi kebijakan
/// Google Play untuk app pengingat; pengguna diarahkan ke layar sistem.
abstract interface class BatteryGuide {
  /// Merek perangkat (huruf kecil), mis. `xiaomi`. Kosong di luar Android.
  Future<String> manufacturer();

  /// True bila NOTS sudah dikecualikan dari optimasi baterai.
  Future<bool> isIgnoringOptimizations();

  /// Layar sistem "Optimasi baterai" (cadangan: info aplikasi).
  Future<bool> openBatterySettings();

  /// Layar "Mulai otomatis" khusus merek; false bila tidak tersedia.
  Future<bool> openAutostartSettings();
}

class MethodChannelBatteryGuide implements BatteryGuide {
  const MethodChannelBatteryGuide();

  static const _channel = MethodChannel('id.nots/battery');

  Future<T?> _call<T>(String method) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<T>(method);
    } on PlatformException catch (e) {
      debugPrint('battery.$method gagal: ${e.code}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String> manufacturer() async =>
      ((await _call<String>('manufacturer')) ?? '').toLowerCase();

  @override
  Future<bool> isIgnoringOptimizations() async =>
      (await _call<bool>('isIgnoringOptimizations')) ?? true;

  @override
  Future<bool> openBatterySettings() async =>
      (await _call<bool>('openBatterySettings')) ?? false;

  @override
  Future<bool> openAutostartSettings() async =>
      (await _call<bool>('openAutostartSettings')) ?? false;
}

final batteryGuideProvider = Provider<BatteryGuide>(
  (ref) => const MethodChannelBatteryGuide(),
);

/// Merek + status optimasi baterai untuk layar panduan.
final batteryStatusProvider =
    FutureProvider.autoDispose<({String brand, bool unrestricted})>((
      ref,
    ) async {
      final guide = ref.watch(batteryGuideProvider);
      return (
        brand: await guide.manufacturer(),
        unrestricted: await guide.isIgnoringOptimizations(),
      );
    });
