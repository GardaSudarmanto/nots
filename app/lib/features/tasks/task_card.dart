import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/utils/due_format.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';

/// Satu baris tugas di Daftar Pengingat (US-4.1). Ditaruh berderet di dalam
/// satu kartu putih bergaris pemisah (mockup beranda).
class TaskCard extends StatelessWidget {
  const TaskCard({
    required this.task,
    required this.now,
    required this.onTap,
    required this.onToggleDone,
    this.showDay = false,
    super.key,
  });

  final Task task;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleDone;

  /// Tampilkan hari di kolom kanan (dipakai di luar pengelompokan per hari).
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urgency = urgencyOf(task, now);
    final due = task.dueAt.toLocal();
    final timeLabel = task.allDay
        ? 'Tanpa jam'
        : showDay
        ? formatDue(task.dueAt, now)
        : '${formatTime(due)} WIB';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: task.isDone,
              semanticLabel: task.isDone
                  ? 'Tandai belum selesai'
                  : 'Tandai selesai',
              onChanged: (v) => onToggleDone(v ?? false),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: task.isDone
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isDone ? AppColors.textSecondary : null,
                      ),
                    ),
                    if (task.course != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.course!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    if (urgency != DueUrgency.normal) ...[
                      const SizedBox(height: AppSpacing.sm),
                      UrgencyChip(task: task, now: now),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    task.isDone ? 'Selesai' : timeLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (task.hasPendingWrites)
                    const Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xs),
                      child: Tooltip(
                        message: 'Belum tersinkron — tersimpan di HP',
                        child: Icon(
                          Icons.cloud_off_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip "Mendekati tenggat" / "Terlambat …" (FR-32). Berteks + berikon,
/// tidak hanya mengandalkan warna (dok 08 §6).
class UrgencyChip extends StatelessWidget {
  const UrgencyChip({required this.task, required this.now, super.key});

  final Task task;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final urgency = urgencyOf(task, now);
    if (urgency == DueUrgency.normal) return const SizedBox.shrink();
    final overdue = urgency == DueUrgency.overdue;
    final color = overdue ? AppColors.danger : AppColors.warning;
    final bg = overdue ? AppColors.dangerBg : AppColors.warningBg;
    final label = overdue ? formatDue(task.dueAt, now) : 'Mendekati tenggat';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            overdue ? Icons.error_outline_rounded : Icons.schedule_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: AppTypeScale.caption,
            ),
          ),
        ],
      ),
    );
  }
}
