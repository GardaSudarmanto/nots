/// Panduan agar pengingat tidak dimatikan sistem (US-1.3). Merek-merek ini
/// dikenal agresif menghentikan app di latar (lihat dontkillmyapp.com).
/// Nama menu bisa sedikit berbeda antarversi OS — teks dibuat umum.
library;

class BrandTips {
  const BrandTips({
    required this.brand,
    required this.steps,
    this.aggressive = true,
    this.hasAutostart = false,
  });

  /// Nama tampilan, mis. "Xiaomi / Redmi / POCO".
  final String brand;
  final List<String> steps;

  /// Merek yang perlu langkah tambahan selain optimasi baterai standar.
  final bool aggressive;

  /// Ada layar "Mulai otomatis" yang bisa dibuka langsung.
  final bool hasAutostart;
}

const _generic = BrandTips(
  brand: 'Android',
  aggressive: false,
  steps: [
    'Buka Pengaturan baterai (tombol di bawah).',
    'Cari NOTS, lalu pilih "Tidak dibatasi" atau "Jangan optimalkan".',
  ],
);

const _tips = <String, BrandTips>{
  'xiaomi': BrandTips(
    brand: 'Xiaomi / Redmi / POCO',
    hasAutostart: true,
    steps: [
      'Buka "Mulai otomatis" (tombol di bawah), lalu nyalakan NOTS.',
      'Pengaturan → Aplikasi → Kelola aplikasi → NOTS → Penghemat baterai → '
          'pilih "Tidak ada batasan".',
      'Buka daftar aplikasi terbaru, tahan kartu NOTS, lalu ketuk ikon gembok '
          'agar tidak ikut dibersihkan.',
    ],
  ),
  'oppo': BrandTips(
    brand: 'OPPO',
    hasAutostart: true,
    steps: [
      'Buka "Mulai otomatis" (tombol di bawah), lalu izinkan NOTS.',
      'Pengaturan → Baterai → Penggunaan baterai aplikasi → NOTS → nyalakan '
          '"Izinkan aktivitas latar belakang".',
      'Kunci NOTS di daftar aplikasi terbaru (tahan kartu → Kunci).',
    ],
  ),
  'realme': BrandTips(
    brand: 'realme',
    hasAutostart: true,
    steps: [
      'Buka "Mulai otomatis" (tombol di bawah), lalu izinkan NOTS.',
      'Pengaturan → Baterai → Penggunaan baterai aplikasi → NOTS → nyalakan '
          '"Izinkan aktivitas latar belakang".',
      'Kunci NOTS di daftar aplikasi terbaru (tahan kartu → Kunci).',
    ],
  ),
  'vivo': BrandTips(
    brand: 'vivo / iQOO',
    hasAutostart: true,
    steps: [
      'Pengaturan → Baterai → Konsumsi daya latar belakang tinggi → '
          'nyalakan NOTS.',
      'i Manager → Manajemen aplikasi → Mulai otomatis → nyalakan NOTS.',
      'Kunci NOTS di daftar aplikasi terbaru.',
    ],
  ),
  'samsung': BrandTips(
    brand: 'Samsung',
    steps: [
      'Pengaturan → Aplikasi → NOTS → Baterai → pilih "Tidak dibatasi".',
      'Pengaturan → Perawatan baterai dan perangkat → Baterai → Batas '
          'penggunaan latar belakang → pastikan NOTS tidak ada di '
          '"Aplikasi tidur" atau "Aplikasi tidur nyenyak".',
    ],
  ),
  'huawei': BrandTips(
    brand: 'Huawei / Honor',
    hasAutostart: true,
    steps: [
      'Pengaturan → Baterai → Peluncuran aplikasi → NOTS → matikan '
          '"Kelola otomatis", lalu nyalakan ketiga pilihan.',
      'Kunci NOTS di daftar aplikasi terbaru.',
    ],
  ),
  'transsion': BrandTips(
    brand: 'Infinix / Tecno / itel',
    steps: [
      'Pengaturan → Baterai → Pengelolaan aplikasi (atau Power Marathon) → '
          'NOTS → izinkan berjalan di latar belakang.',
      'Phone Master → Mulai otomatis → nyalakan NOTS.',
      'Kunci NOTS di daftar aplikasi terbaru.',
    ],
  ),
};

const _aliases = {
  'redmi': 'xiaomi',
  'poco': 'xiaomi',
  'oneplus': 'oppo',
  'iqoo': 'vivo',
  'honor': 'huawei',
  'infinix': 'transsion',
  'tecno': 'transsion',
  'itel': 'transsion',
};

/// Panduan untuk merek `Build.MANUFACTURER` (huruf kecil).
BrandTips tipsFor(String manufacturer) {
  final m = manufacturer.trim().toLowerCase();
  return _tips[_aliases[m] ?? m] ?? _generic;
}

/// Langkah umum yang selalu ditampilkan setelah langkah khusus merek.
const kGenericBatterySteps = [
  'Setelah mengubah pengaturan, coba "Uji pengingat 2 menit lagi" lalu kunci '
      'layar — notifikasi harus muncul tepat waktu.',
];
