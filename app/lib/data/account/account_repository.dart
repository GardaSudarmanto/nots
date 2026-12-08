import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/consent.dart';
import '../tasks/task_providers.dart';

/// Hasil `exportData` (docs/07).
class DataExport {
  const DataExport({required this.fileName, required this.json});

  final String fileName;
  final String json;
}

enum AccountFailure {
  offline('Butuh internet untuk ini. Coba lagi saat online.'),
  unknown('Gagal. Coba lagi sebentar, ya.');

  const AccountFailure(this.message);
  final String message;
}

class AccountException implements Exception {
  const AccountException(this.failure);
  final AccountFailure failure;

  @override
  String toString() => 'AccountException($failure)';
}

/// Akun & hak data pengguna (US-1.4, FR-40, FR-44, docs/10 §2).
abstract interface class AccountRepository {
  /// `null` bila dokumen profil belum dibuat backend (`onUserCreate`).
  Stream<Consents?> consents(String uid);

  Future<void> acceptPrivacy(String uid, {required DateTime at});

  Future<void> setAiImprovement(String uid, {required bool enabled});

  /// Menghapus semua data + akun Auth di server. Melempar [AccountException].
  Future<void> deleteAccount();

  Future<DataExport> exportData();
}

class FirebaseAccountRepository implements AccountRepository {
  FirebaseAccountRepository(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.doc('users/$uid');

  @override
  Stream<Consents?> consents(String uid) => _user(uid).snapshots().map((s) {
    if (!s.exists) return null;
    final c = s.data()?['consents'];
    if (c is! Map) return const Consents();
    final at = c['acceptedAt'];
    return Consents(
      privacyVersion: c['privacyVersion'] as String?,
      acceptedAt: at is Timestamp ? at.toDate() : null,
      aiImprovement: c['aiImprovement'] == true,
    );
  });

  // Update per field (bukan set) — rules hanya mengizinkan field `consents`
  // & `updatedAt` berubah; offline tetap tersimpan lalu tersinkron.
  @override
  Future<void> acceptPrivacy(String uid, {required DateTime at}) => _user(uid)
      .update({
        'consents.privacyVersion': kPrivacyVersion,
        'consents.acceptedAt': Timestamp.fromDate(at),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> setAiImprovement(String uid, {required bool enabled}) =>
      _user(uid).update({
        'consents.aiImprovement': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> deleteAccount() async {
    await _call('deleteAccount', {'confirm': 'HAPUS'});
  }

  @override
  Future<DataExport> exportData() async {
    final data = await _call('exportData', const {});
    if (data case {'fileName': final String name, 'json': final String json}) {
      return DataExport(fileName: name, json: json);
    }
    throw const AccountException(AccountFailure.unknown);
  }

  Future<Object?> _call(String name, Map<String, Object?> payload) async {
    try {
      final res = await _functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(minutes: 2)),
          )
          .call<Object?>(payload);
      return res.data;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('$name gagal: code=${e.code}');
      throw AccountException(
        e.code == 'unavailable' || e.code == 'deadline-exceeded'
            ? AccountFailure.offline
            : AccountFailure.unknown,
      );
    }
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) =>
      throw UnimplementedError('accountRepositoryProvider belum di-override'),
);

/// Persetujuan pengguna yang sedang masuk (null = profil belum ada).
final consentsProvider = StreamProvider<Consents?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(accountRepositoryProvider).consents(uid);
});
