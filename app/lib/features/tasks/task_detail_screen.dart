import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/clock.dart';
import '../../core/utils/due_format.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import 'task_card.dart';
import 'task_feedback.dart';

/// Detail tugas: semua field, daftar pengingat, edit, selesai, hapus (US-4.3).
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({required this.taskId, super.key});

  final String taskId;

  static const deleteKey = Key('detail.delete');
  static const editKey = Key('detail.edit');
  static const toggleDoneKey = Key('detail.toggleDone');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return ref
        .watch(taskByIdProvider(taskId))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const _Gone(),
          data: (task) =>
              task == null ? const _Gone() : _detail(context, ref, task, now),
        );
  }

  Widget _detail(BuildContext context, WidgetRef ref, Task task, DateTime now) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            key: editKey,
            tooltip: 'Ubah',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(Routes.editTask(task.id)),
          ),
          IconButton(
            key: deleteKey,
            tooltip: 'Hapus',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _confirmDelete(context, ref, task),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          if (task.course != null)
            Text(
              task.course!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          Text(task.title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.md),
          _Row(
            icon: Icons.event_rounded,
            text: task.allDay
                ? '${formatDueLong(task.dueAt)} (tanpa jam)'
                : formatDueLong(task.dueAt),
          ),
          if (task.isDone)
            const _Row(icon: Icons.check_circle_rounded, text: 'Sudah selesai')
          else
            Padding(
              padding: const EdgeInsets.only(left: 32, top: AppSpacing.xs),
              child: UrgencyChip(task: task, now: now),
            ),
          if (task.hasPendingWrites)
            const _Row(
              icon: Icons.cloud_off_rounded,
              text: 'Belum tersinkron — tersimpan di HP, dikirim saat online.',
            ),
          const SizedBox(height: AppSpacing.xl),
          Text('Pengingat', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          if (task.reminders.isEmpty)
            Text('Tidak ada pengingat.', style: theme.textTheme.bodyMedium)
          else
            for (final r in task.reminders)
              _Row(
                icon: r.fireAt.isAfter(now)
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                text:
                    '${offsetLabel(r.offsetMin)} sebelum · '
                    '${r.fireAt.isAfter(now) ? formatDue(r.fireAt, now) : 'sudah lewat'}',
              ),
          if (task.notes != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Text('Catatan', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(task.notes!, style: theme.textTheme.bodyLarge),
          ],
          if (task.sourceSnippet != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(switch (task.source) {
              TaskSource.voice => 'Dari rekaman',
              TaskSource.photo || TaskSource.shareImage => 'Dari foto',
              _ => 'Dari pesan',
            }, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(
              '“${task.sourceSnippet!}”',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: task.isDone
              ? OutlinedButton(
                  key: toggleDoneKey,
                  onPressed: () =>
                      setDoneWithUndo(context, ref, task, done: false),
                  child: const Text('Tandai belum selesai'),
                )
              : FilledButton.icon(
                  key: toggleDoneKey,
                  onPressed: () {
                    setDoneWithUndo(context, ref, task, done: true);
                    context.pop();
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Tandai selesai'),
                ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Task task,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus tugas ini?'),
        content: Text('"${task.title}" dan pengingatnya akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(taskActionsProvider);
    context.pop();
    deleteWithUndo(messenger, actions, task);
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}

class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: Text('Tugas tidak ditemukan.')),
  );
}
