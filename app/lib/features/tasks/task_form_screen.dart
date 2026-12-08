import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/clock.dart';
import '../../core/utils/due_format.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/task.dart';
import '../../domain/task_logic.dart';
import '../notifications/notification_permission.dart';
import 'task_analytics.dart';

/// Buat manual (US-2.5) & edit tugas (US-4.3). [taskId] null = buat baru.
class TaskFormScreen extends ConsumerWidget {
  const TaskFormScreen({this.taskId, super.key});

  final String? taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = taskId;
    if (id == null) return const _TaskForm(initial: null);

    return ref
        .watch(taskByIdProvider(id))
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const _NotFound(),
          data: (task) =>
              task == null ? const _NotFound() : _TaskForm(initial: task),
        );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: Text('Tugas tidak ditemukan.')),
  );
}

class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({required this.initial});

  final Task? initial;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  static const titleKey = Key('form.title');
  static const saveKey = Key('form.save');

  late final TextEditingController _title;
  late final TextEditingController _course;
  late final TextEditingController _notes;
  late DateTime _date; // lokal, jam diabaikan
  TimeOfDay? _time; // null = tanpa jam (23.59)
  late Set<int> _offsets;
  Map<String, String> _errors = const {};

  bool get _isNew => widget.initial == null;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    _title = TextEditingController(text: t?.title);
    _course = TextEditingController(text: t?.course);
    _notes = TextEditingController(text: t?.notes);
    if (t != null) {
      final due = t.dueAt.toLocal();
      _date = DateTime(due.year, due.month, due.day);
      _time = t.allDay ? null : TimeOfDay(hour: due.hour, minute: due.minute);
      _offsets = {for (final r in t.reminders) r.offsetMin};
    } else {
      // Default: besok, tanpa jam (23.59) — cukup ketik judul lalu simpan.
      final now = ref.read(clockProvider)();
      _date = DateTime(now.year, now.month, now.day + 1);
      _time = null;
      _offsets = {...kDefaultReminderOffsets};
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _course.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime get _dueAt =>
      combineDue(_date, hour: _time?.hour, minute: _time?.minute);

  TaskDraft get _draft {
    final now = ref.read(clockProvider)();
    return TaskDraft(
      title: _title.text,
      course: _course.text,
      notes: _notes.text,
      dueAt: _dueAt,
      allDay: _time == null,
      // Pengingat yang waktunya sudah lewat tidak disimpan.
      reminderOffsetsMin: [
        for (final o in _offsets)
          if (isOffsetAvailable(_dueAt, o, now)) o,
      ],
      source: widget.initial?.source ?? TaskSource.manual,
      sourceSnippet: widget.initial?.sourceSnippet,
    );
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) && _isNew ? today : _date,
      firstDate: _isNew ? today : DateTime(2020),
      lastDate: today.add(const Duration(days: 730)),
      helpText: 'Pilih tanggal tenggat',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 23, minute: 59),
      helpText: 'Jam tenggat',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final now = ref.read(clockProvider)();
    final draft = _draft;
    final errors = validateDraft(draft, now: now, isNew: _isNew);
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    final messenger = ScaffoldMessenger.of(context);
    // US-1.2: pre-prompt izin saat pertama kali menyimpan pengingat.
    // Penyimpanan tetap jalan walau izin ditolak.
    final notificationsOn = draft.reminderOffsetsMin.isEmpty
        ? true
        : await ensureNotificationPermission(context, ref);
    if (!mounted) return;

    final actions = ref.read(taskActionsProvider);
    if (_isNew) {
      actions.create(draft);
      logRemindersScheduled(ref, [draft]);
      // Pastikan tugas baru terlihat di daftar.
      ref
          .read(reminderFilterProvider.notifier)
          .select(filterShowing(draft.dueAt, now));
    } else {
      actions.update(widget.initial!.id, draft);
    }
    final message = switch ((_isNew, notificationsOn)) {
      (_, false) => 'Tersimpan, tapi notifikasi mati — pengingat tidak muncul.',
      (true, true) when draft.reminderOffsetsMin.isNotEmpty =>
        'Pengingat dijadwalkan 🎉',
      (true, true) => 'Tugas disimpan.',
      (false, true) => 'Perubahan disimpan.',
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    if (_isNew) {
      context.go(Routes.reminders);
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final theme = Theme.of(context);
    final due = _dueAt;
    final choices = {...kReminderOffsetChoices, ..._offsets}.toList()
      ..sort((a, b) => b.compareTo(a));
    final anyAvailable = choices.any((o) => isOffsetAvailable(due, o, now));

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Pengingat baru' : 'Ubah tugas'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Tutup',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.reminders),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextField(
              key: titleKey,
              controller: _title,
              autofocus: _isNew,
              maxLength: kMaxTitleLength,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Judul tugas',
                hintText: 'mis. Laporan praktikum modul 3',
                errorText: _errors['title'],
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _course,
              maxLength: kMaxCourseLength,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Mata kuliah (opsional)',
                errorText: _errors['course'],
                counterText: '',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Tenggat', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 18),
                    label: Text(
                      DateFormat('EEE, d MMM y', 'id_ID').format(_date),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded, size: 18),
                    label: Text(_time == null ? 'Atur jam' : formatTime(due)),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tanpa jam'),
              subtitle: const Text('Dianggap tenggat pukul 23.59'),
              value: _time == null,
              onChanged: (v) => setState(
                () => _time = v ? null : const TimeOfDay(hour: 23, minute: 59),
              ),
            ),
            if (_errors['due'] != null)
              Text(
                _errors['due']!,
                style: const TextStyle(color: AppColors.danger),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text('Ingatkan aku', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final o in choices)
                  FilterChip(
                    label: Text('${offsetLabel(o)} sebelum'),
                    selected:
                        _offsets.contains(o) && isOffsetAvailable(due, o, now),
                    onSelected: isOffsetAvailable(due, o, now)
                        ? (sel) => setState(
                            () => sel ? _offsets.add(o) : _offsets.remove(o),
                          )
                        : null,
                  ),
              ],
            ),
            if (!anyAvailable && due.isAfter(now))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'Tenggat kurang dari 1 jam lagi — tidak ada pengingat '
                  'yang bisa dijadwalkan.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            TextField(
              controller: _notes,
              maxLength: kMaxNotesLength,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Catatan (opsional)',
                errorText: _errors['notes'],
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      // Aksi utama di bawah, terjangkau ibu jari (NFR-44).
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: FilledButton(
            key: saveKey,
            onPressed: _save,
            child: Text(_isNew ? 'Simpan pengingat' : 'Simpan perubahan'),
          ),
        ),
      ),
    );
  }
}

/// Kunci publik untuk test.
abstract final class TaskFormKeys {
  static const title = _TaskFormState.titleKey;
  static const save = _TaskFormState.saveKey;
}
