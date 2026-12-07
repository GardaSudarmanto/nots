import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import 'task_repository.dart';

typedef WriteErrorHandler = void Function(Object error, StackTrace stack);

class FirestoreTaskRepository implements TaskRepository {
  FirestoreTaskRepository(this._db, {WriteErrorHandler? onWriteError})
    : _onWriteError = onWriteError ?? _ignore;

  final FirebaseFirestore _db;
  final WriteErrorHandler _onWriteError;

  static void _ignore(Object _, StackTrace _) {}

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('tasks');

  @override
  Stream<List<Task>> watchTasks(String uid) =>
      _col(uid)
          .where('status', whereIn: ['active', 'done'])
          .snapshots(includeMetadataChanges: true)
          .map((snap) => snap.docs.map(taskFromDoc).toList());

  @override
  String create(String uid, TaskDraft draft, {required DateTime now}) {
    final ref = _col(uid).doc();
    _fire(ref.set(taskCreateData(draft, now: now)));
    return ref.id;
  }

  @override
  void update(
    String uid,
    String taskId,
    TaskDraft draft, {
    required DateTime now,
  }) {
    _fire(_col(uid).doc(taskId).update(taskUpdateData(draft, now: now)));
  }

  @override
  void setDone(
    String uid,
    String taskId, {
    required bool done,
    required DateTime now,
  }) {
    _fire(
      _col(uid).doc(taskId).update({
        'status': done ? 'done' : 'active',
        'completedAt': done ? Timestamp.fromDate(now) : null,
        'updatedAt': Timestamp.fromDate(now),
      }),
    );
  }

  @override
  void delete(String uid, String taskId, {required DateTime now}) {
    _fire(
      _col(uid)
          .doc(taskId)
          .update({'status': 'deleted', 'updatedAt': Timestamp.fromDate(now)}),
    );
  }

  @override
  void restore(String uid, String taskId, {required DateTime now}) {
    _fire(
      _col(uid).doc(taskId).update({
        'status': 'active',
        'completedAt': null,
        'updatedAt': Timestamp.fromDate(now),
      }),
    );
  }

  /// Future tulis Firestore baru selesai saat server mengonfirmasi; saat
  /// offline itu bisa lama sekali. UI tidak menunggu — cukup tangkap error.
  void _fire(Future<void> write) {
    unawaited(write.catchError(_onWriteError));
  }
}

// ---------------------------------------------------------------------------
// Mapping — publik agar bisa dites & dipakai ulang. Bentuk harus lolos
// firestore.rules (validTask) — lihat functions/test/rules.
// ---------------------------------------------------------------------------

Map<String, Object?> _draftFields(TaskDraft d) {
  final title = d.title.trim();
  final course = cleanOptional(d.course);
  final notes = cleanOptional(d.notes);
  return {
    'title': title,
    'course': course,
    'notes': notes,
    'dueAt': Timestamp.fromDate(d.dueAt),
    'allDay': d.allDay,
    'reminders': [
      for (final r in computeReminders(d.dueAt, d.reminderOffsetsMin))
        {'offsetMin': r.offsetMin, 'fireAt': Timestamp.fromDate(r.fireAt)},
    ],
    'searchText': buildSearchText(title: title, course: course, notes: notes),
  };
}

Map<String, Object?> taskCreateData(TaskDraft d, {required DateTime now}) => {
  ..._draftFields(d),
  'status': 'active',
  'source': d.source.wire,
  'captureId': null,
  'aiAssisted': false,
  'completedAt': null,
  'createdAt': Timestamp.fromDate(now),
  'updatedAt': Timestamp.fromDate(now),
};

Map<String, Object?> taskUpdateData(TaskDraft d, {required DateTime now}) => {
  ..._draftFields(d),
  'updatedAt': Timestamp.fromDate(now),
};

Task taskFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
  final d = doc.data() ?? const <String, dynamic>{};
  DateTime ts(Object? v, DateTime fallback) =>
      v is Timestamp ? v.toDate() : fallback;
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);

  final reminders = <Reminder>[];
  final rawReminders = d['reminders'];
  if (rawReminders is List) {
    for (final r in rawReminders) {
      if (r is Map && r['offsetMin'] is num && r['fireAt'] is Timestamp) {
        reminders.add(
          Reminder(
            offsetMin: (r['offsetMin'] as num).toInt(),
            fireAt: (r['fireAt'] as Timestamp).toDate(),
          ),
        );
      }
    }
  }

  return Task(
    id: doc.id,
    title: d['title'] as String? ?? '(tanpa judul)',
    course: d['course'] as String?,
    notes: d['notes'] as String?,
    dueAt: ts(d['dueAt'], epoch),
    allDay: d['allDay'] as bool? ?? false,
    reminders: reminders,
    status: switch (d['status']) {
      'done' => TaskStatus.done,
      'deleted' => TaskStatus.deleted,
      _ => TaskStatus.active,
    },
    source: TaskSourceWire.parse(d['source'] as String?),
    captureId: d['captureId'] as String?,
    aiAssisted: d['aiAssisted'] as bool? ?? false,
    completedAt: d['completedAt'] is Timestamp
        ? (d['completedAt'] as Timestamp).toDate()
        : null,
    createdAt: ts(d['createdAt'], epoch),
    updatedAt: ts(d['updatedAt'], epoch),
    hasPendingWrites: doc.metadata.hasPendingWrites,
  );
}
