import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/clock.dart';
import '../../data/tasks/task_providers.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/extraction.dart';
import '../../domain/review_logic.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import '../notifications/notification_permission.dart';
import '../tasks/task_analytics.dart';
import 'capture_controller.dart';

/// Layar 7 — Tinjau Hasil (US-3.1–3.4).
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});

  static const approveKey = Key('review.approve');
  static const editTextKey = Key('review.editText');
  static const manualKey = Key('review.manual');
  static Key titleKey(String id) => Key('review.title.$id');
  static Key courseKey(String id) => Key('review.course.$id');
  static Key dateKey(String id) => Key('review.date.$id');
  static Key timeKey(String id) => Key('review.time.$id');
  static Key checkKey(String id) => Key('review.check.$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(captureProvider);
    final now = ref.watch(clockProvider)();
    final drafts = state.drafts;

    // Layar Tangkap mengembalikan sesi ke mode edit setelah pop.
    void editText() => context.pop();

    if (state.result == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Belum ada hasil untuk ditinjau.')),
      );
    }

    if (drafts.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tinjau hasil')),
        body: _EmptyResult(onEditText: editText),
      );
    }

    final selectedCount = drafts.where((d) => d.selected).length;
    final ready = canApprove(drafts, now: now);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          drafts.length == 1
              ? 'Tinjau hasil'
              : 'Tinjau ${drafts.length} usulan',
        ),
        actions: [
          TextButton(
            key: editTextKey,
            onPressed: editText,
            child: const Text('Ubah teks'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _AiDisclaimer(),
              const SizedBox(height: AppSpacing.md),
              for (final d in drafts) ...[
                _ProposalCard(
                  key: ValueKey(d.id),
                  draft: d,
                  now: now,
                  showCheckbox: drafts.length > 1,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _ReminderChoices(drafts: drafts, now: now),
              const SizedBox(height: AppSpacing.md),
              _SourceText(text: state.result!.sourceText),
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                key: approveKey,
                onPressed: ready ? () => _approve(context, ref) : null,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  selectedCount > 1
                      ? 'Setujui dan jadwalkan ($selectedCount)'
                      : 'Setujui dan jadwalkan',
                ),
              ),
              if (!ready && selectedCount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Lengkapi yang ditandai dulu sebelum menyetujui.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final state = ref.read(captureProvider);
    final now = ref.read(clockProvider)();
    final tasks = [
      for (final d in state.drafts)
        if (d.selected)
          d.toTaskDraft(
            offsets: state.offsets.toList(),
            now: now,
            captureId: state.captureId,
            source: state.taskSource,
          ),
    ];
    final anyReminder = tasks.any((t) => t.reminderOffsetsMin.isNotEmpty);
    final messenger = ScaffoldMessenger.of(context);
    final notificationsOn = anyReminder
        ? await ensureNotificationPermission(context, ref)
        : true;
    if (!context.mounted) return;

    // Offline-first: tersimpan lokal & notifikasi dijadwalkan dari cache
    // (US-3.3), sinkron ke server saat online.
    final actions = ref.read(taskActionsProvider);
    for (final t in tasks) {
      actions.create(t);
    }
    _logApproval(ref, state, tasks);
    final earliest = tasks
        .map((t) => t.dueAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    ref
        .read(reminderFilterProvider.notifier)
        .select(filterShowing(earliest, now));

    final n = tasks.length;
    final message = !notificationsOn
        ? 'Tersimpan, tapi notifikasi mati — pengingat tidak muncul.'
        : anyReminder
        ? (n == 1 ? 'Pengingat dijadwalkan 🎉' : '$n pengingat dijadwalkan 🎉')
        : (n == 1 ? 'Tugas disimpan.' : '$n tugas disimpan.');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    ref.read(captureProvider.notifier).reset();
    context.go(Routes.reminders);
  }
}

/// review_field_edited (proxy akurasi AI) + reminder_scheduled (docs/11).
void _logApproval(WidgetRef ref, CaptureState state, List<TaskDraft> tasks) {
  final analytics = ref.read(analyticsProvider);
  final proposals = {
    for (final p in state.result?.proposals ?? const <ExtractionProposal>[])
      p.id: p,
  };
  for (final d in state.drafts) {
    final p = proposals[d.id];
    if (!d.selected || p == null) continue;
    for (final field in editedFields(p, d)) {
      unawaited(analytics.reviewFieldEdited(field));
    }
  }
  logRemindersScheduled(
    ref,
    tasks,
    secondsSinceCaptureStart: ref
        .read(captureProvider.notifier)
        .secondsSinceStart(),
  );
}

class _AiDisclaimer extends StatelessWidget {
  const _AiDisclaimer();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 18,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'AI bisa salah. Cek dulu sebelum dijadwalkan.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _ProposalCard extends ConsumerWidget {
  const _ProposalCard({
    required this.draft,
    required this.now,
    required this.showCheckbox,
    super.key,
  });

  final ProposalDraft draft;
  final DateTime now;
  final bool showCheckbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(captureProvider.notifier);
    void update(ProposalDraft Function(ProposalDraft) f) =>
        notifier.updateDraft(draft.id, f);
    final issue = draft.selected ? blockingIssue(draft, now: now) : null;
    final date = draft.date;

    Future<void> pickDate() async {
      final today = DateTime(now.year, now.month, now.day);
      final initial = date == null || date.isBefore(today) ? today : date;
      final picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: today,
        lastDate: today.add(const Duration(days: 730)),
        helpText: 'Pilih tanggal tenggat',
      );
      if (picked != null) update((d) => d.withDate(picked));
    }

    Future<void> pickTime() async {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(
          hour: draft.hour ?? 23,
          minute: draft.minute ?? 59,
        ),
        helpText: 'Jam tenggat',
      );
      if (picked != null) {
        update((d) => d.withTime(picked.hour, picked.minute));
      }
    }

    return Opacity(
      opacity: draft.selected ? 1 : 0.55,
      child: Card(
        color: AppColors.ai,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text('Usulan AI', style: theme.textTheme.labelLarge),
                  ),
                  if (draft.needsReview)
                    const _ReviewChip()
                  else
                    const SizedBox.shrink(),
                  if (showCheckbox)
                    Checkbox(
                      key: ReviewScreen.checkKey(draft.id),
                      value: draft.selected,
                      onChanged: (v) =>
                          update((d) => d.copyWith(selected: v ?? false)),
                    ),
                ],
              ),
              if (draft.needsReview)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    draft.reasons.map((r) => r.label).join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: ReviewScreen.titleKey(draft.id),
                initialValue: draft.title,
                enabled: draft.selected,
                maxLength: kMaxTitleLength,
                decoration: const InputDecoration(
                  labelText: 'Judul tugas',
                  counterText: '',
                ),
                onChanged: (v) => update((d) => d.withTitle(v)),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: ReviewScreen.courseKey(draft.id),
                initialValue: draft.course,
                enabled: draft.selected,
                decoration: const InputDecoration(
                  labelText: 'Mata kuliah (opsional)',
                ),
                onChanged: (v) => update((d) => d.copyWith(course: v)),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: ReviewScreen.dateKey(draft.id),
                      onPressed: draft.selected ? pickDate : null,
                      icon: const Icon(Icons.event_rounded),
                      label: Text(
                        date == null
                            ? 'Pilih tanggal'
                            : DateFormat('EEE, d MMM y', 'id_ID').format(date),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: ReviewScreen.timeKey(draft.id),
                      onPressed: draft.selected ? pickTime : null,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        draft.allDay
                            ? 'Tanpa jam · 23.59'
                            : '${draft.hour.toString().padLeft(2, '0')}.'
                                  '${draft.minute.toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
                ],
              ),
              if (issue != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    issue,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              if (draft.sourceSpan != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    '“${draft.sourceSpan}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewChip extends StatelessWidget {
  const _ReviewChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.warning),
      ),
      child: const Text(
        'Perlu dicek',
        style: TextStyle(
          color: AppColors.warning,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ReminderChoices extends ConsumerWidget {
  const _ReminderChoices({required this.drafts, required this.now});

  final List<ProposalDraft> drafts;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offsets = ref.watch(captureProvider.select((s) => s.offsets));
    final choices = [...kReminderOffsetChoices]..sort((a, b) => b.compareTo(a));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ingatkan aku', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final o in choices)
              FilterChip(
                label: Text('${offsetLabel(o)} sebelum'),
                selected: offsets.contains(o) && offsetUsable(o, drafts, now),
                onSelected: offsetUsable(o, drafts, now)
                    ? (_) => ref.read(captureProvider.notifier).toggleOffset(o)
                    : null,
              ),
          ],
        ),
        if (choices.any((o) => !offsetUsable(o, drafts, now)))
          Text(
            'Pilihan yang abu-abu sudah lewat untuk tenggat ini.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

class _SourceText extends StatelessWidget {
  const _SourceText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: const Text('Teks asli'),
        shape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        children: [SelectableText(text)],
      ),
    );
  }
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult({required this.onEditText});

  final VoidCallback onEditText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 64,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Tidak ketemu tugas di pesan ini.',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Isi manual saja, atau ubah teksnya lalu coba lagi.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            key: ReviewScreen.manualKey,
            onPressed: () => context.pushReplacement(Routes.newTask),
            child: const Text('Isi manual'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(onPressed: onEditText, child: const Text('Ubah teks')),
        ],
      ),
    );
  }
}
