import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/clock.dart';
import '../../core/utils/greeting.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import '../notifications/notification_permission.dart';
import '../tasks/task_card.dart';
import '../tasks/task_feedback.dart';

/// Layar 2 — Daftar Pengingat (US-4.1).
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  static const newTaskButtonKey = Key('reminders.newTask');
  static const searchKey = Key('reminders.search');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final now = ref.watch(clockProvider)();
    final filter = ref.watch(reminderFilterProvider);
    final allTasks = ref.watch(tasksProvider);
    final filtered = ref.watch(filteredTasksProvider);
    final theme = Theme.of(context);
    final hasAnyTask = allTasks.value?.isNotEmpty ?? false;

    return Scaffold(
      floatingActionButton: hasAnyTask
          ? FloatingActionButton.extended(
              key: newTaskButtonKey,
              onPressed: () => context.push(Routes.newTask),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Pengingat baru'),
            )
          : null,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              sliver: SliverList.list(
                children: [
                  Text(
                    greetingFor(now, name: user?.displayName),
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Ini tugas yang perlu kamu ingat.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (hasAnyTask) ...[
                    const SizedBox(height: AppSpacing.md),
                    const NotificationStatusBanner(),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  // Membuka layar Cari (US-4.2) dengan keyboard siap.
                  TextField(
                    key: searchKey,
                    readOnly: true,
                    enabled: hasAnyTask,
                    onTap: () => context.push(Routes.search),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Cari tugas atau mata kuliah',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in ReminderFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            child: ChoiceChip(
                              label: Text(f.label),
                              selected: f == filter,
                              onSelected: (_) => ref
                                  .read(reminderFilterProvider.notifier)
                                  .select(f),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ...filtered.when(
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(semanticsLabel: 'Memuat'),
                  ),
                ),
              ],
              error: (_, _) => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    icon: Icons.cloud_off_rounded,
                    title: 'Gagal memuat tugas.',
                    body: 'Periksa koneksi lalu buka ulang aplikasi.',
                  ),
                ),
              ],
              data: (tasks) => tasks.isEmpty
                  ? [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: hasAnyTask
                            ? _EmptyForFilter(filter: filter)
                            : const _FirstRunEmpty(),
                      ),
                    ]
                  : [
                      SliverPadding(
                        // Ruang bawah agar kartu terakhir tidak tertutup FAB.
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          0,
                          AppSpacing.lg,
                          96,
                        ),
                        sliver: SliverList.separated(
                          itemCount: tasks.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, i) =>
                              _taskCard(context, ref, tasks[i], now),
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _taskCard(BuildContext context, WidgetRef ref, Task t, DateTime now) {
    return TaskCard(
      key: ValueKey(t.id),
      task: t,
      now: now,
      onTap: () => context.push(Routes.taskDetail(t.id)),
      onToggleDone: (done) => setDoneWithUndo(context, ref, t, done: done),
    );
  }
}

class _FirstRunEmpty extends StatelessWidget {
  const _FirstRunEmpty();

  @override
  Widget build(BuildContext context) {
    return _Message(
      icon: Icons.inbox_outlined,
      title: 'Belum ada tugas.',
      body: 'Tempel pesan dari grup untuk mulai.',
      action: FilledButton.icon(
        key: RemindersScreen.newTaskButtonKey,
        onPressed: () => context.push(Routes.newTask),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Pengingat baru'),
      ),
    );
  }
}

class _EmptyForFilter extends StatelessWidget {
  const _EmptyForFilter({required this.filter});

  final ReminderFilter filter;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (filter) {
      ReminderFilter.today => (
        'Tidak ada tugas hari ini.',
        'Santai dulu, atau cek tab "7 hari".',
      ),
      ReminderFilter.tomorrow => ('Besok kosong.', 'Belum ada tenggat besok.'),
      ReminderFilter.week => (
        'Seminggu ini aman.',
        'Tidak ada tenggat 7 hari ke depan.',
      ),
      ReminderFilter.all => ('Semua tugas sudah beres.', 'Mantap! 🎉'),
      ReminderFilter.done => (
        'Belum ada tugas selesai.',
        'Centang tugas yang sudah kamu kerjakan.',
      ),
    };
    return _Message(
      icon: Icons.check_circle_outline_rounded,
      title: title,
      body: body,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: AppColors.textSecondary),
          const SizedBox(height: AppSpacing.lg),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.xl),
            action!,
          ],
        ],
      ),
    );
  }
}
