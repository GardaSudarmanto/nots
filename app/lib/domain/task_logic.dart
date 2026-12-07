/// Logika domain tugas — fungsi murni, tanpa Flutter/Firebase, agar mudah
/// dites (NFR-60: cakupan ≥ 80%).
library;

import 'task.dart';

/// Pilihan offset pengingat di UI (US-3.2) dalam menit.
const kReminderOffsetChoices = [1440, 180, 60];

/// Default bila pengguna belum mengatur (keputusan D-06): 1 hari + 3 jam.
const kDefaultReminderOffsets = [1440, 180];

const kMaxReminders = 5; // FR-21
const kMaxTitleLength = 140;
const kMaxCourseLength = 80;
const kMaxNotesLength = 2000;

/// Hitung pengingat dari tenggat. Offset duplikat dibuang, maks [kMaxReminders],
/// urut dari yang paling awal berbunyi.
List<Reminder> computeReminders(DateTime dueAt, Iterable<int> offsetsMin) {
  final unique = offsetsMin.where((o) => o >= 0).toSet().toList()
    ..sort((a, b) => b.compareTo(a));
  return [
    for (final o in unique.take(kMaxReminders))
      Reminder(
        offsetMin: o,
        fireAt: dueAt.subtract(Duration(minutes: o)),
      ),
  ];
}

/// Offset yang waktunya masih di masa depan (yang lewat dinonaktifkan di UI).
bool isOffsetAvailable(DateTime dueAt, int offsetMin, DateTime now) =>
    dueAt.subtract(Duration(minutes: offsetMin)).isAfter(now);

/// Label offset untuk UI: "1 hari", "3 jam", "30 menit".
String offsetLabel(int offsetMin) {
  if (offsetMin % 1440 == 0) return '${offsetMin ~/ 1440} hari';
  if (offsetMin % 60 == 0) return '${offsetMin ~/ 60} jam';
  return '$offsetMin menit';
}

/// Gabungkan tanggal (lokal) + jam. Tanpa jam → 23.59 (FR-18).
DateTime combineDue(DateTime date, {int? hour, int? minute}) => DateTime(
  date.year,
  date.month,
  date.day,
  hour ?? 23,
  hour == null ? 59 : (minute ?? 0),
);

/// Teks pencarian: huruf kecil, tanpa aksen, spasi dirapikan (FR-31).
String buildSearchText({
  required String title,
  String? course,
  String? notes,
  String? snippet,
}) {
  final raw = [title, course, notes, snippet].whereType<String>().join(' ');
  final normalized = normalizeForSearch(raw);
  return normalized.length > 4000 ? normalized.substring(0, 4000) : normalized;
}

String normalizeForSearch(String input) {
  const from = 'àáâãäåèéêëìíîïòóôõöùúûüýÿñç';
  const to = 'aaaaaaeeeeiiiiooooouuuuyync';
  final buf = StringBuffer();
  for (final ch in input.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Rapikan input teks: trim; kosong → null.
String? cleanOptional(String? v) {
  final t = v?.trim() ?? '';
  return t.isEmpty ? null : t;
}

// ---------------------------------------------------------------------------
// Status tenggat & filter daftar (US-4.1, FR-30, FR-32)
// ---------------------------------------------------------------------------

enum DueUrgency { overdue, dueSoon, normal }

/// Lewat tenggat → overdue; ≤ 24 jam → dueSoon (chip "Mendekati tenggat").
DueUrgency urgencyOf(Task t, DateTime now) {
  if (t.isDone) return DueUrgency.normal;
  if (!t.dueAt.isAfter(now)) return DueUrgency.overdue;
  if (t.dueAt.difference(now) <= const Duration(hours: 24)) {
    return DueUrgency.dueSoon;
  }
  return DueUrgency.normal;
}

enum ReminderFilter {
  today('Hari ini'),
  tomorrow('Besok'),
  week('7 hari'),
  all('Semua'),
  done('Selesai');

  const ReminderFilter(this.label);
  final String label;
}

DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Terapkan filter. Semua perbandingan tanggal memakai waktu lokal.
///
/// - Hari ini: aktif yang terlambat ATAU tenggat hari ini (yang terlambat
///   tetap muncul agar tidak terlupakan).
/// - Besok: aktif dengan tenggat besok.
/// - 7 hari: aktif yang terlambat atau tenggat sebelum hari ke-7.
/// - Semua: semua yang aktif.
/// - Selesai: yang selesai, terbaru di atas.
List<Task> applyFilter(List<Task> tasks, ReminderFilter filter, DateTime now) {
  final today = _startOfDay(now);
  final tomorrow = today.add(const Duration(days: 1));
  final dayAfter = today.add(const Duration(days: 2));
  final weekEnd = today.add(const Duration(days: 7));

  if (filter == ReminderFilter.done) {
    final done = tasks.where((t) => t.status == TaskStatus.done).toList()
      ..sort(
        (a, b) => (b.completedAt ?? b.updatedAt).compareTo(
          a.completedAt ?? a.updatedAt,
        ),
      );
    return done;
  }

  bool keep(Task t) {
    final due = t.dueAt.toLocal();
    final overdue = !t.dueAt.isAfter(now);
    return switch (filter) {
      ReminderFilter.today => overdue || due.isBefore(tomorrow),
      ReminderFilter.tomorrow =>
        !due.isBefore(tomorrow) && due.isBefore(dayAfter),
      ReminderFilter.week => due.isBefore(weekEnd),
      ReminderFilter.all => true,
      ReminderFilter.done => false,
    };
  }

  return tasks.where((t) => t.status == TaskStatus.active && keep(t)).toList()
    ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
}

/// Validasi form buat/edit. Mengembalikan pesan error per field (kosong = OK).
Map<String, String> validateDraft(
  TaskDraft d, {
  required DateTime now,
  required bool isNew,
}) {
  final errors = <String, String>{};
  final title = d.title.trim();
  if (title.isEmpty) {
    errors['title'] = 'Judul tugas wajib diisi.';
  } else if (title.length > kMaxTitleLength) {
    errors['title'] = 'Judul maksimal $kMaxTitleLength karakter.';
  }
  if ((d.course?.length ?? 0) > kMaxCourseLength) {
    errors['course'] = 'Nama mata kuliah maksimal $kMaxCourseLength karakter.';
  }
  if ((d.notes?.length ?? 0) > kMaxNotesLength) {
    errors['notes'] = 'Catatan maksimal $kMaxNotesLength karakter.';
  }
  if (isNew && !d.dueAt.isAfter(now)) {
    errors['due'] = 'Tenggatnya sudah lewat. Pilih waktu yang akan datang.';
  }
  if (d.reminderOffsetsMin.length > kMaxReminders) {
    errors['reminders'] = 'Maksimal $kMaxReminders pengingat.';
  }
  return errors;
}

/// Filter terkecil yang menampilkan tugas dengan tenggat [dueAt] — dipakai
/// setelah menyimpan agar tugas baru langsung terlihat di daftar.
ReminderFilter filterShowing(DateTime dueAt, DateTime now) {
  final today = _startOfDay(now);
  final due = dueAt.toLocal();
  if (!dueAt.isAfter(now) || due.isBefore(today.add(const Duration(days: 1)))) {
    return ReminderFilter.today;
  }
  if (due.isBefore(today.add(const Duration(days: 2)))) {
    return ReminderFilter.tomorrow;
  }
  if (due.isBefore(today.add(const Duration(days: 7)))) {
    return ReminderFilter.week;
  }
  return ReminderFilter.all;
}

/// Potongan teks asal yang disimpan di tugas, dipangkas ke batas rules.
String? clipSnippet(String? s) {
  final c = cleanOptional(s);
  if (c == null) return null;
  return c.length > kMaxSourceSnippet ? c.substring(0, kMaxSourceSnippet) : c;
}

/// Pencarian klien (US-4.2): semua kata kueri harus muncul di judul, matkul,
/// catatan, atau teks sumber. Tanpa aksen & tidak peka huruf besar.
bool matchesSearch(Task task, String query) {
  final words = normalizeForSearch(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return false;
  final haystack = buildSearchText(
    title: task.title,
    course: task.course,
    notes: task.notes,
    snippet: task.sourceSnippet,
  );
  return words.every(haystack.contains);
}

/// Hasil pencarian: aktif dulu (tenggat terdekat), lalu yang selesai.
List<Task> searchTasks(Iterable<Task> tasks, String query) {
  final hits = tasks
      .where((t) => t.status != TaskStatus.deleted && matchesSearch(t, query))
      .toList();
  hits.sort((a, b) {
    if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
    return a.isDone
        ? (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt)
        : a.dueAt.compareTo(b.dueAt);
  });
  return hits;
}
