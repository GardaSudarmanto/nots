import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/router/routes.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/share/share_intake.dart';
import '../../data/tasks/task_providers.dart';
import 'capture_controller.dart';

/// Menerima konten "Bagikan ke NOTS" (US-2.4, FR-13) dan membukanya setelah
/// pengguna masuk. Share yang datang sebelum login disimpan di
/// [pendingShareProvider] lalu dilanjutkan begitu login selesai.
class ShareIntakeHost extends ConsumerStatefulWidget {
  const ShareIntakeHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ShareIntakeHost> createState() => _ShareIntakeHostState();
}

class _ShareIntakeHostState extends ConsumerState<ShareIntakeHost> {
  StreamSubscription<SharedPayload>? _sub;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    final source = ref.read(shareSourceProvider);
    if (source == null) return;
    unawaited(
      source.initial().then((p) {
        if (p != null && mounted) _receive(p);
      }),
    );
    _sub = source.stream.listen(_receive);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _receive(SharedPayload payload) {
    ref.read(pendingShareProvider.notifier).receive(payload);
    _schedule();
  }

  /// Dua frame: biarkan router menyelesaikan redirect login dulu.
  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      binding.addPostFrameCallback((_) {
        _scheduled = false;
        if (mounted) _open();
      });
      binding.ensureVisualUpdate();
    });
    // Share bisa datang saat tidak ada frame terjadwal (app diam).
    binding.ensureVisualUpdate();
  }

  void _open() {
    if (ref.read(currentUidProvider) == null) return;
    final payload = ref.read(pendingShareProvider.notifier).take();
    if (payload == null) return;

    final capture = ref.read(captureProvider.notifier);
    final String target;
    Uint8List? extra;
    if (payload.isImage) {
      capture.startPhoto(origin: CaptureOrigin.share);
      target = Routes.capturePhoto;
      extra = payload.imageBytes;
    } else {
      capture.reset(text: payload.text!, origin: CaptureOrigin.share);
      target = Routes.share;
    }

    final router = ref.read(routerProvider);
    final here = router.routerDelegate.currentConfiguration.uri.path;
    if (here == Routes.splash || here == Routes.welcome) {
      router.go(target, extra: extra);
    } else {
      unawaited(router.push(target, extra: extra));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentUidProvider, (_, uid) {
      if (uid != null && ref.read(pendingShareProvider) != null) _schedule();
    });
    return widget.child;
  }
}
