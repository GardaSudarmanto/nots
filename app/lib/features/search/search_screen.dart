import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/clock.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/task_logic.dart';
import '../../core/widgets/nots_ui.dart';
import '../tasks/task_card.dart';
import '../tasks/task_feedback.dart';

/// Cari (US-4.2): judul, mata kuliah, catatan, dan teks sumber — di
/// perangkat, dari tugas yang sudah termuat (juga saat offline).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  static const fieldKey = Key('search.field');
  static const clearKey = Key('search.clear');

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final tasks = ref.watch(tasksProvider).value ?? const [];
    final query = _query.text.trim();
    final hits = query.isEmpty ? null : searchTasks(tasks, query);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          key: SearchScreen.fieldKey,
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari tugas, matkul, atau isi pesan',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    key: SearchScreen.clearKey,
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(_query.clear),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      body: SafeArea(
        child: hits == null
            ? _Hint(
                text: 'Ketik judul, mata kuliah, atau kata dari pesan aslinya.',
                style: theme.textTheme.bodyMedium,
              )
            : hits.isEmpty
            ? _Hint(
                text: 'Tidak ada tugas yang cocok dengan "$query".',
                style: theme.textTheme.bodyMedium,
              )
            : ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: hits.length + 1,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Text(
                      '${hits.length} tugas ditemukan',
                      style: theme.textTheme.bodySmall,
                    );
                  }
                  final t = hits[i - 1];
                  return SoftCard(
                    key: ValueKey(t.id),
                    padding: EdgeInsets.zero,
                    child: TaskCard(
                      task: t,
                      now: now,
                      showDay: true,
                      onTap: () => context.push(Routes.taskDetail(t.id)),
                      onToggleDone: (done) =>
                          setDoneWithUndo(context, ref, t, done: done),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.xl),
    child: Text(text, style: style, textAlign: TextAlign.center),
  );
}
