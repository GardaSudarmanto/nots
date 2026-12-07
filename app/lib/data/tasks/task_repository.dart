import '../../domain/task.dart';

/// Kontrak penyimpanan tugas. Implementasi: [FirestoreTaskRepository].
///
/// Offline-first (FR-25, NFR-13): method tulis kembali segera setelah
/// perubahan masuk cache lokal — TIDAK menunggu server. Kegagalan sinkron
/// (mis. ditolak rules) dilaporkan lewat `onWriteError`.
abstract interface class TaskRepository {
  /// Semua tugas berstatus active & done milik [uid].
  Stream<List<Task>> watchTasks(String uid);

  /// Mengembalikan id tugas baru.
  String create(String uid, TaskDraft draft, {required DateTime now});

  void update(
    String uid,
    String taskId,
    TaskDraft draft, {
    required DateTime now,
  });

  void setDone(
    String uid,
    String taskId, {
    required bool done,
    required DateTime now,
  });

  /// Soft delete: status → deleted, dihapus permanen backend setelah 30 hari.
  void delete(String uid, String taskId, {required DateTime now});

  /// Batalkan soft delete (tombol "Urungkan").
  void restore(String uid, String taskId, {required DateTime now});
}
