import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/router/routes.dart';
import '../../core/utils/clock.dart';
import '../../data/notifications/notification_gateway.dart';
import '../../data/notifications/notification_providers.dart';
import '../../data/tasks/task_providers.dart';
import '../../data/telemetry/telemetry.dart';
import '../../domain/task.dart';

/// Menjaga notifikasi terjadwal tetap sinkron dengan data (FR-22, FR-23)
/// dan menangani ketukan notifikasi. Dipasang sekali di atas router.
class ReminderSyncHost extends ConsumerStatefulWidget {
  const ReminderSyncHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ReminderSyncHost> createState() => _ReminderSyncHostState();
}

class _ReminderSyncHostState extends ConsumerState<ReminderSyncHost>
    with WidgetsBindingObserver {
  StreamSubscription<NotificationTap>? _taps;

  /// Ketukan yang membuka app; diproses setelah status login diketahui agar
  /// tidak tertimpa redirect splash → daftar.
  NotificationTap? _pendingLaunch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _taps = ref.read(notificationTapsProvider).listen(_onTap);
    _pendingLaunch = ref.read(launchNotificationTapProvider);
    if (_pendingLaunch != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _flushLaunch());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_taps?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref.invalidate(notificationStatusProvider);
    final tasks = ref.read(tasksProvider).value;
    if (tasks != null) _reconcile(tasks);
  }

  void _reconcile(List<Task> tasks) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    unawaited(
      ref
          .read(reminderSchedulerProvider)
          .reconcile(uid: uid, tasks: tasks, now: ref.read(clockProvider)())
          .then<void>(
            (_) {},
            onError: (Object e) => debugPrint('Rekonsiliasi gagal: $e'),
          ),
    );
  }

  void _flushLaunch() {
    final launch = _pendingLaunch;
    if (launch == null || !mounted) return;
    if (ref.read(currentUidProvider) != launch.payload.uid) return;
    _pendingLaunch = null;
    // Satu frame lagi: biarkan router menyelesaikan redirect login dulu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_onTap(launch));
    });
  }

  Future<void> _onTap(NotificationTap tap) async {
    unawaited(ref.read(analyticsProvider).notifAction(tap.actionId ?? 'open'));
    if (tap.actionId == null) {
      // Notifikasi akun lain (sisa sebelum ganti akun) → abaikan.
      if (ref.read(currentUidProvider) != tap.payload.uid) return;
      unawaited(
        ref.read(routerProvider).push(Routes.taskDetail(tap.payload.taskId)),
      );
      return;
    }
    await ref.read(notificationActionHandlerProvider).handle(tap);
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(tasksProvider, (_, next) {
        final tasks = next.value;
        if (tasks != null && !next.isLoading) _reconcile(tasks);
      })
      ..listen(currentUidProvider, (prev, next) {
        if (prev != null && next == null) {
          unawaited(ref.read(reminderSchedulerProvider).clear());
        }
        if (next != null) _flushLaunch();
      });
    return widget.child;
  }
}
