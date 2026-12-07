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
  Future<Task?> getTask(String uid, String taskId) async {
    try {
      final snap = await _col(uid).doc(taskId).get();
      return snap.exists ? taskFromDoc(snap) : null;
    } on FirebaseException catch (e, st) {
      _onWriteError(e, st);
      return null;
    }
  }

  @override
  String create(String uid, TaskDraft draft, {required DateTime now}) {
    final ref = _col(uid).doc();
    unawaited(_guard(ref.set(taskCreateData(draft, now: now))));
    return ref.id;
  }

  @override
  Future<void> update(
    String uid,
    String taskId,
    TaskDraft draft, {
    required DateTime now,
  }) => _guard(_col(uid).doc(taskId).update(taskUpdateData(draft, now: now)));

  @override
  Future<void> setDone(
    String uid,
    String taskId, {
    required bool done,
    required DateTime now,
  }) => _guard(
    _col(uid).doc(taskId).update({
      'status': done ? 'done' : 'active',
      'completedAt': done ? Timestamp.fromDate(now) : null,
      'updatedAt': Timestamp.fromDate(now),
    }),
  );

  @override
  Future<void> snooze(
    String uid,
    String taskId, {
    required int offsetMin,
    required DateTime until,
    required DateTime now,
  }) async {
    // Baca dari cache/server lalu tulis ulang array (transaksi tidak bisa
    // offline). Konflik antar-perangkat jarang & tidak berbahaya di sini.
    final task = await getTask(uid, taskId);
    if (task == null) return;
    final reminders = [
      for (final r in task.reminders)
        r.offsetMin == offsetMin ? r.snoozed(until) : r,
    ];
    await _guard(
      _col(uid).doc(taskId).update({
        'reminders': remindersToFirestore(reminders),
        'updatedAt': Timestamp.fromDate(now),
      }),
    );
  }

  @override
  Future<void> delete(String uid, String taskId, {required DateTime now}) =>
      _guard(
        _col(uid).doc(taskId).update({
          'status': 'deleted',
          'updatedAt': Timestamp.fromDate(now),
        }),
      );

  @override
  Future<void> restore(String uid, String taskId, {required DateTime now}) =>
      _guard(
        _col(uid).doc(taskId).update({
          'status': 'active',
          'completedAt': null,
          'updatedAt': Timestamp.fromDate(now),
        }),
      );

  /// Future tulis Firestore baru selesai saat server mengonfirmasi. Error
  /// dialihkan ke [_onWriteError] agar Future tidak pernah melempar.
  Future<void> _guard(Future<void> write) => write.catchError(_onWriteError);
}

// ---------------------------------------------------------------------------
// Mapping — publik agar bisa dites & dipakai ulang. Bentuk harus lolos
// firestore.rules (validTask) — lihat functions/test/rules.
// ---------------------------------------------------------------------------

Map<String, Object?> _draftFields(TaskDraft d) {
  final title = d.title.trim();
  final course = cleanOptional(d.course);
  final notes = cleanOptional(d.notes);
  final snippet = clipSnippet(d.sourceSnippet);
  return {
    'title': title,
    'course': course,
    'notes': notes,
    'dueAt': Timestamp.fromDate(d.dueAt),
    'allDay': d.allDay,
    'reminders': remindersToFirestore(
      computeReminders(d.dueAt, d.reminderOffsetsMin),
    ),
    'sourceSnippet': snippet,
    'searchText': buildSearchText(
      title: title,
      course: course,
      notes: notes,
      snippet: snippet,
    ),
  };
}

Map<String, Object?> taskCreateData(TaskDraft d, {required DateTime now}) => {
  ..._draftFields(d),
  'status': 'active',
  'source': d.source.wire,
  'captureId': d.captureId,
  'aiAssisted': d.aiAssisted,
  'completedAt': null,
  'createdAt': Timestamp.fromDate(now),
  'updatedAt': Timestamp.fromDate(now),
};

Map<String, Object?> taskUpdateData(TaskDraft d, {required DateTime now}) => {
  ..._draftFields(d),
  'updatedAt': Timestamp.fromDate(now),
};

List<Map<String, Object?>> remindersToFirestore(List<Reminder> reminders) => [
  for (final r in reminders)
    {
      'offsetMin': r.offsetMin,
      'fireAt': Timestamp.fromDate(r.fireAt),
      if (r.snoozedUntil != null)
        'snoozedUntil': Timestamp.fromDate(r.snoozedUntil!),
    },
];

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
        final snooze = r['snoozedUntil'];
        reminders.add(
          Reminder(
            offsetMin: (r['offsetMin'] as num).toInt(),
            fireAt: (r['fireAt'] as Timestamp).toDate(),
            snoozedUntil: snooze is Timestamp ? snooze.toDate() : null,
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
    sourceSnippet: d['sourceSnippet'] as String?,
    completedAt: d['completedAt'] is Timestamp
        ? (d['completedAt'] as Timestamp).toDate()
        : null,
    createdAt: ts(d['createdAt'], epoch),
    updatedAt: ts(d['updatedAt'], epoch),
    hasPendingWrites: doc.metadata.hasPendingWrites,
  );
}
