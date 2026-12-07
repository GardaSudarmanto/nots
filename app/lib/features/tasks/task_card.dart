import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/utils/due_format.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';

/// Kartu tugas di Daftar Pengingat (US-4.1).
class TaskCard extends StatelessWidget {
  const TaskCard({
    required this.task,
    required this.now,
    required this.onTap,
    required this.onToggleDone,
    super.key,
  });

  final Task task;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urgency = urgencyOf(task, now);
    final subtitle = [
      if (task.course != null) task.course!,
      if (task.isDone)
        'Selesai'
      else if (urgency != DueUrgency.overdue)
        formatDue(task.dueAt, now),
    ].join(' · ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Checkbox(
                value: task.isDone,
                shape: const CircleBorder(),
                semanticLabel: task.isDone
                    ? 'Tandai belum selesai'
                    : 'Tandai selesai',
                onChanged: (v) => onToggleDone(v ?? false),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: task.isDone
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.isDone ? AppColors.textSecondary : null,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                    ],
                    if (urgency != DueUrgency.normal) ...[
                      const SizedBox(height: AppSpacing.xs),
                      UrgencyChip(task: task, now: now),
                    ],
                  ],
                ),
              ),
              if (task.hasPendingWrites)
                const Padding(
                  padding: EdgeInsets.only(left: AppSpacing.sm),
                  child: Tooltip(
                    message: 'Belum tersinkron — tersimpan di HP',
                    child: Icon(
                      Icons.cloud_off_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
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
    final label = overdue ? formatDue(task.dueAt, now) : 'Mendekati tenggat';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          overdue ? Icons.error_outline_rounded : Icons.schedule_rounded,
          size: 16,
          color: color,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: AppTypeScale.caption,
          ),
        ),
      ],
    );
  }
}
