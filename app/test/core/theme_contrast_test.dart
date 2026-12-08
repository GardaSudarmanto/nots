import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nots/core/theme/tokens.dart';
import 'package:nots/core/utils/contrast.dart';

/// Menjaga NFR-41: kontras teks ≥ 4,5:1 (WCAG AA).
void main() {
  const minAA = 4.5;
  const backgrounds = {
    'bg (krem)': AppColors.bg,
    'surface': AppColors.surface,
    'ai (mint)': AppColors.ai,
    'warningBg': AppColors.warningBg,
    'track': AppColors.track,
  };
  const foregrounds = {
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'primary': AppColors.primary,
    'warning': AppColors.warning,
    'danger': AppColors.danger,
  };

  for (final bg in backgrounds.entries) {
    for (final fg in foregrounds.entries) {
      test('${fg.key} di atas ${bg.key} ≥ 4,5:1', () {
        expect(contrastRatio(fg.value, bg.value), greaterThanOrEqualTo(minAA));
      });
    }
  }

  test('chip: warning di atas warningBg, danger di atas dangerBg', () {
    expect(
      contrastRatio(AppColors.warning, AppColors.warningBg),
      greaterThanOrEqualTo(minAA),
    );
    expect(
      contrastRatio(AppColors.danger, AppColors.dangerBg),
      greaterThanOrEqualTo(minAA),
    );
  });

  test('teks tombol utama (onPrimary di atas primary) ≥ 4,5:1', () {
    expect(
      contrastRatio(AppColors.onPrimary, AppColors.primary),
      greaterThanOrEqualTo(minAA),
    );
  });

  test('sanity: hitam vs putih = 21', () {
    expect(
      contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.01),
    );
  });
}
