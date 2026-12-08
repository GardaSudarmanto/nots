import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/clock.dart';
import '../../data/tasks/task_providers.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/task.dart';

/// Tandai selesai/belum + snackbar "Urungkan" (US-4.3).
void setDoneWithUndo(
  BuildContext context,
  WidgetRef ref,
  Task task, {
  required bool done,
}) {
  final actions = ref.read(taskActionsProvider);
  actions.setDone(task.id, done: done);
  if (done) {
    final now = ref.read(clockProvider)();
    unawaited(
      ref
          .read(analyticsProvider)
          .taskCompleted(beforeDue: now.isBefore(task.dueAt)),
    );
  }
  _showUndo(
    ScaffoldMessenger.of(context),
    done ? 'Tugas ditandai selesai.' : 'Tugas dibuka lagi.',
    () => actions.setDone(task.id, done: !done),
  );
}

/// Hapus (soft delete) + snackbar "Urungkan". Ambil messenger SEBELUM
/// navigasi keluar dari layar.
void deleteWithUndo(
  ScaffoldMessengerState messenger,
  TaskActions actions,
  Task task,
) {
  actions.delete(task.id);
  _showUndo(messenger, 'Tugas dihapus.', () => actions.restore(task.id));
}

void _showUndo(
  ScaffoldMessengerState messenger,
  String message,
  VoidCallback undo,
) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(label: 'Urungkan', onPressed: undo),
      ),
    );
}
