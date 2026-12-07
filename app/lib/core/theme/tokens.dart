import 'dart:ui';

/// Design tokens NOTS — sumber: docs/08-ui-ux.md §3 (BP Tabel 8).
/// Ubah nilai di sini, bukan di widget.
abstract final class AppColors {
  /// Latar krem.
  static const bg = Color(0xFFFBF7F0);
  static const surface = Color(0xFFFFFFFF);

  /// Hijau teal — warna aksi utama.
  static const primary = Color(0xFF0F766E);
  static const onPrimary = Color(0xFFFFFFFF);

  /// Mint — area yang dibantu AI.
  static const ai = Color(0xFFDDF5EC);

  static const textPrimary = Color(0xFF1F2A27);

  /// Abu-hijau — teks sekunder.
  static const textSecondary = Color(0xFF5E6F69);

  /// "Mendekati tenggat", "Perlu dicek".
  /// Digelapkan dari #B45309 agar kontras ≥ 4,5:1 di atas mint (NFR-41).
  static const warning = Color(0xFFA34A06);

  /// Hapus, terlambat.
  static const danger = Color(0xFFB91C1C);

  static const outline = Color(0xFFE4DDD0);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppRadius {
  static const input = 12.0;
  static const card = 16.0;
  static const pill = 999.0;
}

abstract final class AppTypeScale {
  static const display = 28.0;
  static const title = 20.0;
  static const body = 16.0;
  static const bodySmall = 14.0;
  static const caption = 12.0;
}

/// Target sentuh minimum (NFR-41).
const kMinTouchTarget = 48.0;
