import 'package:flutter_test/flutter_test.dart';
import 'package:nots/domain/task.dart';
import 'package:nots/domain/task_logic.dart';

import '../helpers/fake_task_repository.dart';

void main() {
  // Senin, 7 Des 2026, 14.05 (waktu lokal test).
  final now = DateTime(2026, 12, 7, 14, 5);

  group('computeReminders (FR-21)', () {
    final due = DateTime(2026, 12, 11, 23, 59);

    test('menghitung fireAt dan mengurutkan dari yang paling awal', () {
      final r = computeReminders(due, [60, 1440, 180]);
      expect(r.map((e) => e.offsetMin), [1440, 180, 60]);
      expect(r.first.fireAt, DateTime(2026, 12, 10, 23, 59));
      expect(r.last.fireAt, DateTime(2026, 12, 11, 22, 59));
    });

    test('membuang duplikat & negatif, maksimal 5', () {
      final r = computeReminders(due, [60, 60, -5, 1, 2, 3, 4, 5, 6]);
      expect(r, hasLength(kMaxReminders));
      expect(r.map((e) => e.offsetMin).toSet(), hasLength(kMaxReminders));
      expect(r.every((e) => e.offsetMin >= 0), isTrue);
    });
  });

  test('isOffsetAvailable: pengingat yang sudah lewat tidak tersedia', () {
    final due = DateTime(2026, 12, 7, 16, 0); // 1 j 55 m lagi
    expect(isOffsetAvailable(due, 60, now), isTrue);
    expect(isOffsetAvailable(due, 180, now), isFalse);
    expect(isOffsetAvailable(due, 1440, now), isFalse);
  });

  test('offsetLabel', () {
    expect(offsetLabel(1440), '1 hari');
    expect(offsetLabel(2880), '2 hari');
    expect(offsetLabel(180), '3 jam');
    expect(offsetLabel(30), '30 menit');
  });

  test('combineDue: tanpa jam → 23.59 (FR-18)', () {
    final d = DateTime(2026, 12, 11, 8, 30);
    expect(combineDue(d), DateTime(2026, 12, 11, 23, 59));
    expect(combineDue(d, hour: 7, minute: 15), DateTime(2026, 12, 11, 7, 15));
    expect(combineDue(d, hour: 7), DateTime(2026, 12, 11, 7, 0));
  });

  group('pencarian (FR-31)', () {
    test('huruf kecil, tanpa aksen, spasi rapi', () {
      expect(
        normalizeForSearch('  Résumé   PBO\nModul 4 '),
        'resume pbo modul 4',
      );
    });

    test('buildSearchText menggabungkan judul, matkul, catatan', () {
      expect(
        buildSearchText(title: 'Kuis', course: 'Basis Data', notes: null),
        'kuis basis data',
      );
    });
  });

  test('cleanOptional', () {
    expect(cleanOptional('  '), isNull);
    expect(cleanOptional(null), isNull);
    expect(cleanOptional(' PBO '), 'PBO');
  });

  group('urgencyOf (FR-32)', () {
    test('terlambat, mendekati (≤ 24 jam), normal', () {
      expect(
        urgencyOf(makeTask(id: 'a', dueAt: DateTime(2026, 12, 7, 13)), now),
        DueUrgency.overdue,
      );
      expect(
        urgencyOf(makeTask(id: 'b', dueAt: DateTime(2026, 12, 8, 14, 5)), now),
        DueUrgency.dueSoon,
      );
      expect(
        urgencyOf(makeTask(id: 'c', dueAt: DateTime(2026, 12, 8, 14, 6)), now),
        DueUrgency.normal,
      );
    });

    test('tugas selesai tidak pernah mendesak', () {
      final t = makeTask(
        id: 'a',
        dueAt: DateTime(2026, 12, 1),
        status: TaskStatus.done,
      );
      expect(urgencyOf(t, now), DueUrgency.normal);
    });
  });

  group('applyFilter (FR-30)', () {
    final overdue = makeTask(
      id: 'overdue',
      dueAt: DateTime(2026, 12, 6, 23, 59),
    );
    final today = makeTask(id: 'today', dueAt: DateTime(2026, 12, 7, 23, 59));
    final tomorrow = makeTask(id: 'tomorrow', dueAt: DateTime(2026, 12, 8, 7));
    final in6 = makeTask(id: 'in6', dueAt: DateTime(2026, 12, 13, 23, 59));
    final in7 = makeTask(id: 'in7', dueAt: DateTime(2026, 12, 14, 0, 0));
    final doneOld = makeTask(
      id: 'doneOld',
      dueAt: DateTime(2026, 12, 5),
      status: TaskStatus.done,
      completedAt: DateTime(2026, 12, 5),
    );
    final doneNew = makeTask(
      id: 'doneNew',
      dueAt: DateTime(2026, 12, 9),
      status: TaskStatus.done,
      completedAt: DateTime(2026, 12, 7),
    );
    final all = [in7, doneOld, tomorrow, in6, overdue, doneNew, today];
    List<String> ids(ReminderFilter f) =>
        applyFilter(all, f, now).map((t) => t.id).toList();

    test('Hari ini = terlambat + hari ini, urut tenggat', () {
      expect(ids(ReminderFilter.today), ['overdue', 'today']);
    });

    test('Besok', () {
      expect(ids(ReminderFilter.tomorrow), ['tomorrow']);
    });

    test('7 hari = sebelum awal hari ke-7 (termasuk terlambat)', () {
      expect(ids(ReminderFilter.week), ['overdue', 'today', 'tomorrow', 'in6']);
    });

    test('Semua = semua yang aktif', () {
      expect(ids(ReminderFilter.all), [
        'overdue',
        'today',
        'tomorrow',
        'in6',
        'in7',
      ]);
    });

    test('Selesai = yang selesai, terbaru di atas', () {
      expect(ids(ReminderFilter.done), ['doneNew', 'doneOld']);
    });
  });

  test('filterShowing memilih filter terkecil yang memuat tenggat', () {
    expect(filterShowing(DateTime(2026, 12, 7, 20), now), ReminderFilter.today);
    expect(
      filterShowing(DateTime(2026, 12, 8, 23, 59), now),
      ReminderFilter.tomorrow,
    );
    expect(
      filterShowing(DateTime(2026, 12, 13, 23, 59), now),
      ReminderFilter.week,
    );
    expect(filterShowing(DateTime(2026, 12, 20), now), ReminderFilter.all);
  });

  group('validateDraft', () {
    TaskDraft draft({
      String title = 'Kuis',
      DateTime? due,
      String? course,
      List<int> offsets = const [60],
    }) => TaskDraft(
      title: title,
      course: course,
      dueAt: due ?? DateTime(2026, 12, 8, 7),
      allDay: false,
      reminderOffsetsMin: offsets,
    );

    test('draft valid', () {
      expect(validateDraft(draft(), now: now, isNew: true), isEmpty);
    });

    test('judul kosong atau terlalu panjang', () {
      expect(
        validateDraft(draft(title: '   '), now: now, isNew: true),
        contains('title'),
      );
      expect(
        validateDraft(draft(title: 'a' * 141), now: now, isNew: true),
        contains('title'),
      );
    });

    test('tenggat lewat ditolak saat buat baru, diizinkan saat edit', () {
      final past = draft(due: DateTime(2026, 12, 7, 9));
      expect(validateDraft(past, now: now, isNew: true), contains('due'));
      expect(
        validateDraft(past, now: now, isNew: false),
        isNot(contains('due')),
      );
    });

    test('mata kuliah terlalu panjang & pengingat > 5', () {
      expect(
        validateDraft(draft(course: 'x' * 81), now: now, isNew: true),
        contains('course'),
      );
      expect(
        validateDraft(
          draft(offsets: [1, 2, 3, 4, 5, 6]),
          now: now,
          isNew: true,
        ),
        contains('reminders'),
      );
    });
  });

  test('TaskSource wire format sesuai firestore.rules', () {
    expect(TaskSource.values.map((s) => s.wire), [
      'text',
      'voice',
      'photo',
      'share_text',
      'share_image',
      'manual',
    ]);
    expect(TaskSourceWire.parse('share_text'), TaskSource.shareText);
    expect(TaskSourceWire.parse('aneh'), TaskSource.manual);
  });
}
