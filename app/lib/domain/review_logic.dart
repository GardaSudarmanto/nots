/// Logika layar Tinjau Hasil (US-3.1–3.4) — fungsi murni, tanpa UI.
library;

import 'extraction.dart';
import 'task.dart';
import 'task_logic.dart';

/// Satu usulan AI yang sedang ditinjau & bisa diedit pengguna.
class ProposalDraft {
  const ProposalDraft({
    required this.id,
    required this.selected,
    required this.title,
    required this.course,
    required this.date,
    required this.hour,
    required this.minute,
    required this.reasons,
    this.sourceSpan,
  });

  /// Dari usulan server. Tanggal & jam dalam zona perangkat.
  factory ProposalDraft.fromProposal(ExtractionProposal p) {
    final due = p.dueAt;
    return ProposalDraft(
      id: p.id,
      selected: true,
      title: p.title ?? '',
      course: p.course ?? '',
      date: due == null ? null : DateTime(due.year, due.month, due.day),
      // US-3.4: tanpa jam → 23.59 (allDay), tetap ditandai "Perlu dicek".
      hour: due == null || p.allDay ? null : due.hour,
      minute: due == null || p.allDay ? null : due.minute,
      reasons: p.needsReview ? p.reviewReasons : const [],
      sourceSpan: p.sourceSpan,
    );
  }

  final String id;
  final bool selected;
  final String title;
  final String course;

  /// Tanggal lokal (jam diabaikan); null = belum diketahui.
  final DateTime? date;

  /// null = tanpa jam (23.59).
  final int? hour;
  final int? minute;

  /// Alasan "Perlu dicek" yang belum ditangani pengguna.
  final List<ReviewReason> reasons;
  final String? sourceSpan;

  bool get needsReview => reasons.isNotEmpty;
  bool get allDay => hour == null;

  DateTime? get dueAt =>
      date == null ? null : combineDue(date!, hour: hour, minute: minute);

  ProposalDraft copyWith({
    bool? selected,
    String? title,
    String? course,
    DateTime? date,
    ({int? hour, int? minute})? time,
    List<ReviewReason>? reasons,
  }) => ProposalDraft(
    id: id,
    selected: selected ?? this.selected,
    title: title ?? this.title,
    course: course ?? this.course,
    date: date ?? this.date,
    hour: time == null ? hour : time.hour,
    minute: time == null ? minute : time.minute,
    reasons: reasons ?? this.reasons,
    sourceSpan: sourceSpan,
  );

  /// Pengguna memilih tanggal sendiri → keraguan soal tanggal selesai dicek.
  ProposalDraft withDate(DateTime date) => copyWith(
    date: date,
    reasons: _without({
      ReviewReason.ambiguousDate,
      ReviewReason.pastDate,
      ReviewReason.lowConfidence,
      if (title.trim().isNotEmpty) ReviewReason.missingField,
    }),
  );

  /// Pengguna memilih jam ([hour] null = tanpa jam / 23.59).
  ProposalDraft withTime(int? hour, int? minute) => copyWith(
    time: (hour: hour, minute: minute),
    reasons: _without({
      ReviewReason.noTime,
      ReviewReason.ambiguousDate,
      ReviewReason.lowConfidence,
    }),
  );

  ProposalDraft withTitle(String value) => copyWith(
    title: value,
    reasons: value.trim().isNotEmpty && date != null
        ? _without({ReviewReason.missingField})
        : null,
  );

  List<ReviewReason> _without(Set<ReviewReason> done) => [
    for (final r in reasons)
      if (!done.contains(r)) r,
  ];

  TaskDraft toTaskDraft({
    required List<int> offsets,
    required DateTime now,
    required String captureId,
    TaskSource source = TaskSource.text,
  }) {
    final due = dueAt!;
    return TaskDraft(
      title: title,
      course: course,
      dueAt: due,
      allDay: allDay,
      // Pengingat yang sudah lewat untuk tugas ini dilewati (US-3.2).
      reminderOffsetsMin: [
        for (final o in offsets)
          if (isOffsetAvailable(due, o, now)) o,
      ],
      source: source,
      captureId: captureId,
      aiAssisted: true,
      sourceSnippet: sourceSpan,
    );
  }
}

/// Masalah yang membuat satu usulan belum bisa disetujui; null = siap.
String? blockingIssue(ProposalDraft d, {required DateTime now}) {
  if (d.title.trim().isEmpty) return 'Isi judul tugas.';
  if (d.title.trim().length > kMaxTitleLength) {
    return 'Judul maksimal $kMaxTitleLength karakter.';
  }
  final due = d.dueAt;
  if (due == null) return 'Pilih tanggal tenggat.';
  if (!due.isAfter(now)) return 'Tenggat sudah lewat — ubah tanggalnya.';
  return null;
}

/// Tombol "Setujui dan jadwalkan" aktif bila ada yang dicentang dan semua
/// yang dicentang siap (US-3.1).
bool canApprove(List<ProposalDraft> drafts, {required DateTime now}) {
  final selected = drafts.where((d) => d.selected);
  return selected.isNotEmpty &&
      selected.every((d) => blockingIssue(d, now: now) == null);
}

/// Pilihan pengingat yang masih mungkin untuk setidaknya satu usulan terpilih.
bool offsetUsable(int offsetMin, List<ProposalDraft> drafts, DateTime now) =>
    drafts.any(
      (d) =>
          d.selected &&
          d.dueAt != null &&
          isOffsetAvailable(d.dueAt!, offsetMin, now),
    );

/// Field usulan AI yang diubah pengguna sebelum disetujui — untuk metrik
/// "tingkat edit tanggal/jam" (docs/11, proxy akurasi AI). Nilai:
/// `title`, `course`, `date`, `time`.
Set<String> editedFields(ExtractionProposal p, ProposalDraft d) {
  final original = ProposalDraft.fromProposal(p);
  return {
    if (d.title.trim() != original.title.trim()) 'title',
    if (d.course.trim() != original.course.trim()) 'course',
    if (d.date != original.date) 'date',
    if (d.hour != original.hour || d.minute != original.minute) 'time',
  };
}
