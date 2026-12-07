import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/greeting.dart';
import '../../data/auth/auth_providers.dart';

enum ReminderFilter {
  today('Hari ini'),
  tomorrow('Besok'),
  week('7 hari'),
  all('Semua');

  const ReminderFilter(this.label);
  final String label;
}

final reminderFilterProvider =
    NotifierProvider<_FilterNotifier, ReminderFilter>(_FilterNotifier.new);

class _FilterNotifier extends Notifier<ReminderFilter> {
  @override
  ReminderFilter build() => ReminderFilter.today;

  void select(ReminderFilter f) => state = f;
}

/// Jam saat ini — di-override di test agar sapaan deterministik.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Layar 2 — Daftar Pengingat. Sprint 1: kerangka + state kosong.
/// Data tugas dari Firestore menyusul di Sprint 2 (US-4.1).
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final now = ref.watch(clockProvider)();
    final filter = ref.watch(reminderFilterProvider);
    final theme = Theme.of(context);

    return Scaffold(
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
                  const SizedBox(height: AppSpacing.lg),
                  const TextField(
                    enabled: false, // aktif di Sprint 7 (US-4.2)
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Cari tugas atau mata kuliah',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final f in ReminderFilter.values)
                        ChoiceChip(
                          label: Text(f.label),
                          selected: f == filter,
                          onSelected: (_) => ref
                              .read(reminderFilterProvider.notifier)
                              .select(f),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyState(),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 64,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Belum ada tugas.', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tempel pesan dari grup untuk mulai.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton.icon(
            onPressed: () => context.go(Routes.create),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Pengingat baru'),
          ),
        ],
      ),
    );
  }
}
