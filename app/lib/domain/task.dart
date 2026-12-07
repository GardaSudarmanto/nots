/// Entitas tugas — skema: docs/05-model-data.md §2 (`users/{uid}/tasks`).
/// Semua waktu disimpan UTC; tampilan memakai waktu lokal perangkat.
library;

enum TaskStatus { active, done, deleted }

enum TaskSource { text, voice, photo, shareText, shareImage, manual }

extension TaskSourceWire on TaskSource {
  /// Nilai di Firestore (snake_case, sesuai rules).
  String get wire => switch (this) {
    TaskSource.text => 'text',
    TaskSource.voice => 'voice',
    TaskSource.photo => 'photo',
    TaskSource.shareText => 'share_text',
    TaskSource.shareImage => 'share_image',
    TaskSource.manual => 'manual',
  };

  static TaskSource parse(String? v) => TaskSource.values.firstWhere(
    (s) => s.wire == v,
    orElse: () => TaskSource.manual,
  );
}

/// Satu pengingat: [offsetMin] menit sebelum tenggat, berbunyi di [fireAt].
/// Bila di-snooze dari notifikasi, berbunyi lagi di [snoozedUntil].
class Reminder {
  const Reminder({
    required this.offsetMin,
    required this.fireAt,
    this.snoozedUntil,
  });

  final int offsetMin;
  final DateTime fireAt;
  final DateTime? snoozedUntil;

  /// Waktu pengingat ini akan (atau seharusnya) berbunyi.
  DateTime get effectiveFireAt => snoozedUntil ?? fireAt;

  Reminder snoozed(DateTime until) =>
      Reminder(offsetMin: offsetMin, fireAt: fireAt, snoozedUntil: until);

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.offsetMin == offsetMin &&
      other.fireAt.isAtSameMomentAs(fireAt) &&
      other.snoozedUntil?.millisecondsSinceEpoch ==
          snoozedUntil?.millisecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(
    offsetMin,
    fireAt.millisecondsSinceEpoch,
    snoozedUntil?.millisecondsSinceEpoch,
  );

  @override
  String toString() => 'Reminder($offsetMin, $fireAt, snooze: $snoozedUntil)';
}

class Task {
  const Task({
    required this.id,
    required this.title,
    required this.dueAt,
    required this.allDay,
    required this.reminders,
    required this.status,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
    this.course,
    this.notes,
    this.captureId,
    this.aiAssisted = false,
    this.sourceSnippet,
    this.completedAt,
    this.hasPendingWrites = false,
  });

  final String id;
  final String title;
  final String? course;
  final String? notes;
  final DateTime dueAt;

  /// True bila jam tidak diketahui → disimpan 23.59 waktu lokal (FR-18).
  final bool allDay;
  final List<Reminder> reminders;
  final TaskStatus status;
  final TaskSource source;
  final String? captureId;
  final bool aiAssisted;

  /// Potongan teks asal usulan AI (pesan/OCR/transkrip) — dicari (US-4.2)
  /// dan ditampilkan di detail.
  final String? sourceSnippet;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Belum terkirim ke server (offline). Tidak disimpan di Firestore.
  final bool hasPendingWrites;

  bool get isDone => status == TaskStatus.done;
}

/// Input form buat/edit (tanpa id & metadata).
class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.dueAt,
    required this.allDay,
    required this.reminderOffsetsMin,
    this.course,
    this.notes,
    this.source = TaskSource.manual,
    this.captureId,
    this.aiAssisted = false,
    this.sourceSnippet,
  });

  final String title;
  final String? course;
  final String? notes;
  final DateTime dueAt;
  final bool allDay;
  final List<int> reminderOffsetsMin;
  final TaskSource source;

  /// Capture asal (usulan AI), null untuk buat manual.
  final String? captureId;

  /// Tugas berasal dari usulan AI yang disetujui pengguna (US-3.3).
  final bool aiAssisted;

  /// Potongan teks asal (≤ [kMaxSourceSnippet]); dipertahankan saat diedit.
  final String? sourceSnippet;
}

const kMaxSourceSnippet = 500;
