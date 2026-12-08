import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/prefs/app_prefs.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/task.dart';

/// `reminder_scheduled` per tugas berpengingat + `first_reminder_scheduled`
/// sekali per perangkat (event aktivasi, docs/11).
void logRemindersScheduled(
  WidgetRef ref,
  Iterable<TaskDraft> tasks, {
  int? secondsSinceCaptureStart,
}) {
  final analytics = ref.read(analyticsProvider);
  var any = false;
  for (final t in tasks) {
    if (t.reminderOffsetsMin.isEmpty) continue;
    any = true;
    unawaited(
      analytics.reminderScheduled(
        source: t.source.wire,
        aiAssisted: t.aiAssisted,
        offsets: t.reminderOffsetsMin.length,
        secondsSinceCaptureStart: secondsSinceCaptureStart,
      ),
    );
  }
  final prefs = ref.read(appPrefsProvider);
  if (any && !prefs.firstReminderLogged) {
    unawaited(analytics.firstReminderScheduled());
    unawaited(prefs.markFirstReminderLogged());
  }
}
