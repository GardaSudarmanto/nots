/// Persetujuan pengguna (docs/05 `consents`, docs/10 §2 UU PDP).
library;

/// Versi Kebijakan Privasi & Syarat yang berlaku. Naikkan bersama
/// `PRIVACY_POLICY_VERSION` (functions/src/common/config.ts) dan tanggal di
/// web/public/privasi.html setiap kali teksnya berubah → pengguna diminta
/// menyetujui ulang.
const kPrivacyVersion = '2026-12';

class Consents {
  const Consents({
    this.privacyVersion,
    this.acceptedAt,
    this.aiImprovement = false,
  });

  final String? privacyVersion;
  final DateTime? acceptedAt;

  /// Boleh memakai koreksi hasil AI untuk memperbaiki prompt (opsional).
  final bool aiImprovement;

  bool get acceptedCurrent => privacyVersion == kPrivacyVersion;
}
