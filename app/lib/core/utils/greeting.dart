/// Sapaan di layar Daftar Pengingat, mis. "Pagi, Naya".
/// Batas jam mengikuti kebiasaan bahasa Indonesia.
String greetingFor(DateTime localTime, {String? name}) {
  final h = localTime.hour;
  final String salam;
  if (h >= 4 && h < 11) {
    salam = 'Pagi';
  } else if (h >= 11 && h < 15) {
    salam = 'Siang';
  } else if (h >= 15 && h < 18) {
    salam = 'Sore';
  } else {
    salam = 'Malam';
  }
  final first = firstName(name);
  return first == null ? salam : '$salam, $first';
}

/// Ambil nama depan dari nama tampilan Google; null bila kosong.
String? firstName(String? displayName) {
  final trimmed = displayName?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  return trimmed.split(RegExp(r'\s+')).first;
}
