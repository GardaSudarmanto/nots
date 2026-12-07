/// Perencanaan notifikasi — fungsi murni. Menentukan notifikasi apa saja
/// yang SEHARUSNYA terjadwal di perangkat, dari daftar tugas.
/// docs/04-arsitektur.md §4.
library;

import 'dart:convert';

import '../core/utils/due_format.dart';
import 'task.dart';

/// Batas notifikasi terjadwal sekaligus. iOS membatasi 64; Android juga punya
/// batas alarm per app. Sisanya dijadwalkan saat rekonsiliasi berikutnya.
const kMaxScheduledNotifications = 60;

/// Snooze bawaan dari tombol notifikasi (US-5.2).
const kDefaultSnooze = Duration(hours: 1);

/// Data yang ikut di notifikasi agar handler latar belakang (app tertutup)
/// tahu harus berbuat apa tanpa state lain.
class NotificationPayload {
  const NotificationPayload({
    required this.uid,
    required this.taskId,
    required this.offsetMin,
    required this.fireAt,
    required this.flavor,
    required this.useEmulator,
  });

  final String uid;
  final String taskId;
  final int offsetMin;
  final DateTime fireAt;

  /// Untuk inisialisasi Firebase yang benar di isolate latar belakang.
  final String flavor;
  final bool useEmulator;

  String encode() => jsonEncode({
    'v': 1,
    'u': uid,
    't': taskId,
    'o': offsetMin,
    'f': fireAt.toUtc().millisecondsSinceEpoch,
    'fl': flavor,
    'e': useEmulator,
  });

  /// Null bila payload kosong/rusak/bukan milik NOTS.
  static NotificationPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['v'] != 1) return null;
      return NotificationPayload(
        uid: m['u'] as String,
        taskId: m['t'] as String,
        offsetMin: (m['o'] as num).toInt(),
        fireAt: DateTime.fromMillisecondsSinceEpoch(
          (m['f'] as num).toInt(),
          isUtc: true,
        ),
        flavor: m['fl'] as String,
        useEmulator: m['e'] as bool,
      );
    } on Object {
      return null;
    }
  }
}

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final String title;
  final String body;
  final NotificationPayload payload;

  DateTime get fireAt => payload.fireAt;
  String get taskId => payload.taskId;

  /// Sama persis (waktu & isi) — tidak perlu dijadwal ulang.
  bool sameAs({required DateTime fireAt, String? title, String? body}) =>
      fireAt.isAtSameMomentAs(this.fireAt) &&
      title == this.title &&
      body == this.body;
}

/// ID notifikasi deterministik per (tugas, offset). FNV-1a 32-bit karena
/// `String.hashCode` di Dart TIDAK stabil antar-proses.
int notificationIdFor(String taskId, int offsetMin) {
  var hash = 0x811c9dc5;
  for (final unit in utf8.encode('$taskId#$offsetMin')) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff; // id notifikasi Android harus int32 positif
}

/// Judul & isi notifikasi (dok 08 §4). Waktu relatif dihitung terhadap saat
/// notifikasi BERBUNYI, bukan saat dijadwalkan ("Besok 23.59" tetap benar).
({String title, String body}) notificationText(Task task, DateTime fireAt) {
  final due = formatDue(task.dueAt, fireAt);
  final course = task.course;
  return (
    title: '⏰ ${task.title}',
    body: course == null ? 'Tenggat $due' : 'Tenggat $due · $course',
  );
}

/// Notifikasi yang seharusnya terjadwal: tugas aktif, waktunya masih di
/// masa depan, maksimal [limit] yang paling dekat.
List<PlannedNotification> planNotifications(
  Iterable<Task> tasks, {
  required String uid,
  required DateTime now,
  required String flavor,
  required bool useEmulator,
  int limit = kMaxScheduledNotifications,
}) {
  final planned = <PlannedNotification>[];
  for (final task in tasks) {
    if (task.status != TaskStatus.active) continue;
    for (final r in task.reminders) {
      final fireAt = r.effectiveFireAt;
      if (!fireAt.isAfter(now)) continue;
      final text = notificationText(task, fireAt);
      planned.add(
        PlannedNotification(
          id: notificationIdFor(task.id, r.offsetMin),
          title: text.title,
          body: text.body,
          payload: NotificationPayload(
            uid: uid,
            taskId: task.id,
            offsetMin: r.offsetMin,
            fireAt: fireAt.toUtc(),
            flavor: flavor,
            useEmulator: useEmulator,
          ),
        ),
      );
    }
  }
  planned.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return planned.take(limit).toList();
}
