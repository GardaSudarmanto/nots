import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/clock.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import '../auth/auth_providers.dart';
import 'task_repository.dart';

/// Di-override di `bootstrap.dart` (Firestore) dan di test (fake).
final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => throw UnimplementedError('taskRepositoryProvider belum di-override'),
);

/// uid pengguna saat ini, null bila belum masuk.
final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).value?.uid,
);

/// Semua tugas aktif & selesai milik pengguna saat ini.
final tasksProvider = StreamProvider<List<Task>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(taskRepositoryProvider).watchTasks(uid);
});

/// Satu tugas berdasarkan id (null bila tidak ada / sudah dihapus).
final taskByIdProvider = Provider.family<AsyncValue<Task?>, String>((ref, id) {
  return ref.watch(tasksProvider).whenData((tasks) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  });
});

class FilterNotifier extends Notifier<ReminderFilter> {
  @override
  ReminderFilter build() => ReminderFilter.today;

  void select(ReminderFilter f) => state = f;
}

final reminderFilterProvider = NotifierProvider<FilterNotifier, ReminderFilter>(
  FilterNotifier.new,
);

/// Daftar setelah filter diterapkan.
final filteredTasksProvider = Provider<AsyncValue<List<Task>>>((ref) {
  final filter = ref.watch(reminderFilterProvider);
  final now = ref.watch(clockProvider)();
  return ref
      .watch(tasksProvider)
      .whenData((tasks) => applyFilter(tasks, filter, now));
});

/// Aksi tulis untuk UI — mengikat uid & jam agar widget tetap sederhana.
class TaskActions {
  TaskActions(this._repo, this._uid, this._now);

  final TaskRepository _repo;
  final String _uid;
  final DateTime Function() _now;

  // UI tidak menunggu konfirmasi server (offline-first) → unawaited.
  String create(TaskDraft d) => _repo.create(_uid, d, now: _now());
  void update(String id, TaskDraft d) =>
      unawaited(_repo.update(_uid, id, d, now: _now()));
  void setDone(String id, {required bool done}) =>
      unawaited(_repo.setDone(_uid, id, done: done, now: _now()));
  void delete(String id) => unawaited(_repo.delete(_uid, id, now: _now()));
  void restore(String id) => unawaited(_repo.restore(_uid, id, now: _now()));
}

final taskActionsProvider = Provider<TaskActions>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw StateError('Aksi tugas dipanggil sebelum masuk');
  return TaskActions(
    ref.watch(taskRepositoryProvider),
    uid,
    ref.watch(clockProvider),
  );
});
