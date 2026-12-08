import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'flavor.dart';

/// Inisialisasi Firebase — dipakai isolate utama (bootstrap) dan isolate
/// latar belakang (aksi notifikasi). Aman dipanggil lebih dari sekali dalam
/// satu proses: SDK native bersifat singleton.
///
/// [clearCache]: kosongkan cache offline Firestore sebelum dipakai (setelah
/// hapus akun, US-1.4) — hanya bisa sebelum instance mulai dipakai.
Future<FirebaseFirestore> initFirebase(
  AppConfig config, {
  bool clearCache = false,
}) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: firebaseOptionsFor(config));
  }
  final firestore = FirebaseFirestore.instance;

  if (config.useEmulator) {
    try {
      await FirebaseAuth.instance.useAuthEmulator(AppConfig.emulatorHost, 9099);
      firestore.useFirestoreEmulator(AppConfig.emulatorHost, 8080);
    } on Object {
      // Sudah terhubung dari isolate lain.
    }
  }
  try {
    // Offline-first (FR-25): cache lokal tanpa batas ukuran.
    firestore.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } on Object {
    // Settings tidak bisa diubah setelah instance dipakai.
  }
  if (clearCache) {
    try {
      await firestore.clearPersistence();
    } on Object {
      // Instance sudah dipakai — dicoba lagi pada pembukaan berikutnya.
      return firestore;
    }
  }
  return firestore;
}
