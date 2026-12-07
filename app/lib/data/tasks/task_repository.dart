import '../../domain/task.dart';

/// Kontrak penyimpanan tugas. Implementasi: [FirestoreTaskRepository].
///
/// Offline-first (FR-25, NFR-13): perubahan langsung masuk cache lokal.
/// Future yang dikembalikan baru selesai saat server mengonfirmasi — saat
/// offline bisa sangat lama — jadi UI TIDAK menunggunya (pakai `unawaited`).
/// Future tidak pernah melempar; kegagalan dilaporkan lewat `onWriteError`.
abstract interface class TaskRepository {
  /// Semua tugas berstatus active & done milik [uid].
  Stream<List<Task>> watchTasks(String uid);

  /// Satu tugas (dari cache bila offline); null bila tidak ada.
  Future<Task?> getTask(String uid, String taskId);

  /// Mengembalikan id tugas baru (tersedia seketika).
  String create(String uid, TaskDraft draft, {required DateTime now});

  Future<void> update(
    String uid,
    String taskId,
    TaskDraft draft, {
    required DateTime now,
  });

  Future<void> setDone(
    String uid,
    String taskId, {
    required bool done,
    required DateTime now,
  });

  /// Tunda pengingat [offsetMin] sampai [until] (US-5.2).
  Future<void> snooze(
    String uid,
    String taskId, {
    required int offsetMin,
    required DateTime until,
    required DateTime now,
  });

  /// Soft delete: status → deleted, dihapus permanen backend setelah 30 hari.
  Future<void> delete(String uid, String taskId, {required DateTime now});

  /// Batalkan soft delete (tombol "Urungkan").
  Future<void> restore(String uid, String taskId, {required DateTime now});
}
