import 'dart:async';

import 'package:nots/data/tasks/task_repository.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/domain/task_logic.dart';

/// Repository in-memory untuk test widget. Meniru perilaku Firestore:
/// watchTasks hanya memancarkan status active & done.
class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository([Iterable<Task> seed = const []]) {
    for (final t in seed) {
      _tasks[t.id] = t;
    }
  }

  final Map<String, Task> _tasks = {};
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  /// Menambah tugas awal (sebelum app dipompa).
  void seed(Iterable<Task> tasks) {
    for (final t in tasks) {
      _tasks[t.id] = t;
    }
  }

  /// Semua tugas termasuk yang deleted (untuk assert).
  Map<String, Task> get all => Map.unmodifiable(_tasks);

  @override
  Stream<List<Task>> watchTasks(String uid) async* {
    yield _visible();
    await for (final _ in _changes.stream) {
      yield _visible();
    }
  }

  List<Task> _visible() =>
      _tasks.values.where((t) => t.status != TaskStatus.deleted).toList();

  @override
  String create(String uid, TaskDraft d, {required DateTime now}) {
    final id = 'task-${_nextId++}';
    _tasks[id] = Task(
      id: id,
      title: d.title.trim(),
      course: cleanOptional(d.course),
      notes: cleanOptional(d.notes),
      dueAt: d.dueAt,
      allDay: d.allDay,
      reminders: computeReminders(d.dueAt, d.reminderOffsetsMin),
      status: TaskStatus.active,
      source: d.source,
      captureId: d.captureId,
      aiAssisted: d.aiAssisted,
      sourceSnippet: clipSnippet(d.sourceSnippet),
      createdAt: now,
      updatedAt: now,
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<Task?> getTask(String uid, String taskId) async {
    final t = _tasks[taskId];
    return t == null || t.status == TaskStatus.deleted ? null : t;
  }

  @override
  Future<void> snooze(
    String uid,
    String taskId, {
    required int offsetMin,
    required DateTime until,
    required DateTime now,
  }) async {
    final t = _tasks[taskId];
    if (t == null) return;
    _tasks[taskId] = _copy(
      t,
      reminders: [
        for (final r in t.reminders)
          r.offsetMin == offsetMin ? r.snoozed(until) : r,
      ],
      updatedAt: now,
    );
    _changes.add(null);
  }

  @override
  Future<void> update(
    String uid,
    String taskId,
    TaskDraft d, {
    required DateTime now,
  }) async {
    final old = _tasks[taskId]!;
    _tasks[taskId] = _copy(
      old,
      title: d.title.trim(),
      course: cleanOptional(d.course),
      notes: cleanOptional(d.notes),
      dueAt: d.dueAt,
      allDay: d.allDay,
      reminders: computeReminders(d.dueAt, d.reminderOffsetsMin),
      updatedAt: now,
    );
    _changes.add(null);
  }

  @override
  Future<void> setDone(
    String uid,
    String taskId, {
    required bool done,
    required DateTime now,
  }) async {
    _setStatus(
      taskId,
      done ? TaskStatus.done : TaskStatus.active,
      now,
      completedAt: done ? now : null,
    );
  }

  @override
  Future<void> delete(
    String uid,
    String taskId, {
    required DateTime now,
  }) async => _setStatus(taskId, TaskStatus.deleted, now);

  @override
  Future<void> restore(
    String uid,
    String taskId, {
    required DateTime now,
  }) async => _setStatus(taskId, TaskStatus.active, now);

  void _setStatus(
    String id,
    TaskStatus s,
    DateTime now, {
    DateTime? completedAt,
  }) {
    _tasks[id] = _copy(
      _tasks[id]!,
      status: s,
      updatedAt: now,
      completedAt: completedAt,
    );
    _changes.add(null);
  }

  static Task _copy(
    Task t, {
    String? title,
    String? course,
    String? notes,
    DateTime? dueAt,
    bool? allDay,
    List<Reminder>? reminders,
    TaskStatus? status,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) => Task(
    id: t.id,
    title: title ?? t.title,
    course: course ?? (title != null ? null : t.course),
    notes: notes ?? (title != null ? null : t.notes),
    dueAt: dueAt ?? t.dueAt,
    allDay: allDay ?? t.allDay,
    reminders: reminders ?? t.reminders,
    status: status ?? t.status,
    source: t.source,
    captureId: t.captureId,
    aiAssisted: t.aiAssisted,
    sourceSnippet: t.sourceSnippet,
    createdAt: t.createdAt,
    updatedAt: updatedAt ?? t.updatedAt,
    completedAt: status == null ? t.completedAt : completedAt,
  );
}

/// Pembuat tugas ringkas untuk test.
Task makeTask({
  required String id,
  required DateTime dueAt,
  String title = 'Tugas',
  String? course,
  String? notes,
  String? sourceSnippet,
  TaskStatus status = TaskStatus.active,
  bool allDay = false,
  List<int> offsets = kDefaultReminderOffsets,
  DateTime? completedAt,
}) => Task(
  id: id,
  title: title,
  course: course,
  notes: notes,
  sourceSnippet: sourceSnippet,
  dueAt: dueAt,
  allDay: allDay,
  reminders: computeReminders(dueAt, offsets),
  status: status,
  source: TaskSource.manual,
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime(2026, 12, 1),
  completedAt: completedAt,
);
