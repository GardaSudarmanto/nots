import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nots/data/tasks/firestore_task_repository.dart';
import 'package:nots/domain/task.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreTaskRepository repo;
  final now = DateTime(2026, 12, 7, 14, 5);
  final due = DateTime(2026, 12, 11, 23, 59);

  const uid = 'naya';
  final draft = TaskDraft(
    title: '  Tugas modul 4 ',
    course: ' PBO ',
    notes: '   ',
    dueAt: due,
    allDay: false,
    reminderOffsetsMin: const [180, 1440],
  );

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreTaskRepository(db);
  });

  Future<Map<String, dynamic>> raw(String id) async =>
      (await db.doc('users/$uid/tasks/$id').get()).data()!;

  test(
    'create menulis dokumen sesuai skema dok 05 & firestore.rules',
    () async {
      final id = repo.create(uid, draft, now: now);
      await pumpEventQueue();
      final d = await raw(id);

      expect(d.keys.toSet(), {
        'title',
        'course',
        'notes',
        'dueAt',
        'allDay',
        'reminders',
        'searchText',
        'sourceSnippet',
        'status',
        'source',
        'captureId',
        'aiAssisted',
        'completedAt',
        'createdAt',
        'updatedAt',
      });
      expect(d['title'], 'Tugas modul 4');
      expect(d['course'], 'PBO');
      expect(d['notes'], isNull, reason: 'spasi saja → null');
      expect((d['dueAt'] as Timestamp).toDate(), due);
      expect(d['status'], 'active');
      expect(d['source'], 'manual');
      expect(d['searchText'], 'tugas modul 4 pbo');
      expect(d['sourceSnippet'], isNull);
      final reminders = (d['reminders'] as List).cast<Map<String, dynamic>>();
      expect(reminders.map((r) => r['offsetMin']), [1440, 180]);
      expect(
        (reminders.first['fireAt'] as Timestamp).toDate(),
        DateTime(2026, 12, 10, 23, 59),
      );
    },
  );

  test('usulan AI yang disetujui menyimpan captureId & aiAssisted', () async {
    final id = repo.create(
      uid,
      TaskDraft(
        title: 'Kuis',
        dueAt: due,
        allDay: false,
        reminderOffsetsMin: const [180],
        source: TaskSource.text,
        captureId: 'cap-1',
        aiAssisted: true,
      ),
      now: now,
    );
    await pumpEventQueue();
    final d = await raw(id);
    expect(d['source'], 'text');
    expect(d['captureId'], 'cap-1');
    expect(d['aiAssisted'], isTrue);
    final back = (await repo.getTask(uid, id))!;
    expect(back.aiAssisted, isTrue);
    expect(back.captureId, 'cap-1');
  });

  test('watchTasks memetakan balik & menyembunyikan yang dihapus', () async {
    final id = repo.create(uid, draft, now: now);
    final doneId = repo.create(uid, draft, now: now);
    final delId = repo.create(uid, draft, now: now);
    await repo.setDone(uid, doneId, done: true, now: now);
    await repo.delete(uid, delId, now: now);
    await pumpEventQueue();

    final tasks = await repo.watchTasks(uid).first;
    expect(tasks.map((t) => t.id).toSet(), {id, doneId});

    final t = tasks.firstWhere((t) => t.id == id);
    expect(t.title, 'Tugas modul 4');
    expect(t.course, 'PBO');
    expect(t.dueAt, due);
    expect(t.status, TaskStatus.active);
    expect(t.reminders.map((r) => r.offsetMin), [1440, 180]);
    final done = tasks.firstWhere((t) => t.id == doneId);
    expect(done.status, TaskStatus.done);
    expect(done.completedAt, now);
  });

  test(
    'update mengubah field & menghitung ulang pengingat, createdAt tetap',
    () async {
      final id = repo.create(uid, draft, now: now);
      final later = now.add(const Duration(hours: 1));
      final newDue = DateTime(2026, 12, 12, 10);
      await repo.update(
        uid,
        id,
        TaskDraft(
          title: 'Kuis',
          dueAt: newDue,
          allDay: false,
          reminderOffsetsMin: const [60],
        ),
        now: later,
      );
      await pumpEventQueue();
      final d = await raw(id);

      expect(d['title'], 'Kuis');
      expect(d['course'], isNull);
      expect((d['createdAt'] as Timestamp).toDate(), now);
      expect((d['updatedAt'] as Timestamp).toDate(), later);
      final reminders = (d['reminders'] as List).cast<Map<String, dynamic>>();
      expect(reminders, hasLength(1));
      expect(
        (reminders.single['fireAt'] as Timestamp).toDate(),
        DateTime(2026, 12, 12, 9),
      );
    },
  );

  test('setDone(false) & restore mengosongkan completedAt', () async {
    final id = repo.create(uid, draft, now: now);
    await repo.setDone(uid, id, done: true, now: now);
    await pumpEventQueue();
    expect((await raw(id))['completedAt'], isNotNull);

    await repo.setDone(uid, id, done: false, now: now);
    await pumpEventQueue();
    expect((await raw(id))['completedAt'], isNull);
    expect((await raw(id))['status'], 'active');

    await repo.delete(uid, id, now: now);
    await repo.restore(uid, id, now: now);
    await pumpEventQueue();
    expect((await raw(id))['status'], 'active');
  });

  test(
    'setDone ke dokumen yang tidak ada tidak melempar (error dialihkan)',
    () async {
      await expectLater(
        repo.setDone(uid, 'tidak-ada', done: true, now: now),
        completes,
      );
    },
  );

  test('snooze menandai satu pengingat & tersimpan ke Firestore', () async {
    final id = repo.create(uid, draft, now: now);
    await pumpEventQueue();
    final until = DateTime(2026, 12, 10, 23, 59).add(const Duration(hours: 1));
    await repo.snooze(uid, id, offsetMin: 1440, until: until, now: now);

    final d = await raw(id);
    final reminders = (d['reminders'] as List).cast<Map<String, dynamic>>();
    expect((reminders[0]['snoozedUntil'] as Timestamp).toDate(), until);
    expect(reminders[1].containsKey('snoozedUntil'), isFalse);

    final t = (await repo.getTask(uid, id))!;
    expect(t.reminders.first.effectiveFireAt, until);
    expect(t.reminders.last.effectiveFireAt, t.reminders.last.fireAt);
  });

  test('getTask: null untuk dokumen yang tidak ada', () async {
    expect(await repo.getTask(uid, 'tidak-ada'), isNull);
  });

  test('tugas pengguna lain tidak ikut terbaca', () async {
    repo.create('orang-lain', draft, now: now);
    await pumpEventQueue();
    expect(await repo.watchTasks(uid).first, isEmpty);
  });

  test('kegagalan tulis dilaporkan ke onWriteError', () async {
    Object? captured;
    final failing = FirestoreTaskRepository(
      db,
      onWriteError: (e, _) => captured = e,
    );
    // Update dokumen yang tidak ada → Firestore melempar not-found.
    await failing.setDone(uid, 'tidak-ada', done: true, now: now);
    await pumpEventQueue();
    expect(captured, isNotNull);
  });

  test('dokumen rusak tetap bisa dipetakan dengan nilai aman', () async {
    await db.doc('users/$uid/tasks/rusak').set({
      'status': 'active',
      'reminders': [
        {'x': 1},
      ],
    });
    final t = (await repo.watchTasks(uid).first).single;
    expect(t.title, '(tanpa judul)');
    expect(t.reminders, isEmpty);
    expect(t.source, TaskSource.manual);
  });
}
