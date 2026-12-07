import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../data/extraction/extraction_repository.dart';
import 'capture_controller.dart';

/// Segmen Teks / Suara / Foto di atas layar Tangkap. Pindah mode = sesi baru.
class CaptureModeSegments extends ConsumerWidget {
  const CaptureModeSegments({
    required this.current,
    this.enabled = true,
    super.key,
  });

  final CaptureKind current;
  final bool enabled;

  static Key keyFor(CaptureKind kind) => Key('capture.mode.${kind.name}');

  void _switch(BuildContext context, WidgetRef ref, CaptureKind kind) {
    if (kind == current) return;
    final capture = ref.read(captureProvider.notifier);
    final route = switch (kind) {
      CaptureKind.text => Routes.captureText,
      CaptureKind.voice => Routes.captureVoice,
      CaptureKind.photo => Routes.capturePhoto,
    };
    switch (kind) {
      case CaptureKind.text:
        capture.reset();
      case CaptureKind.voice:
        capture.startVoice();
      case CaptureKind.photo:
        capture.startPhoto();
    }
    context.pushReplacement(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SegmentedButton<CaptureKind>(
      segments: [
        ButtonSegment(
          value: CaptureKind.text,
          icon: Icon(
            Icons.content_paste_rounded,
            key: keyFor(CaptureKind.text),
          ),
          label: const Text('Teks'),
        ),
        ButtonSegment(
          value: CaptureKind.voice,
          icon: Icon(Icons.mic_none_rounded, key: keyFor(CaptureKind.voice)),
          label: const Text('Suara'),
        ),
        ButtonSegment(
          value: CaptureKind.photo,
          icon: Icon(
            Icons.photo_camera_outlined,
            key: keyFor(CaptureKind.photo),
          ),
          label: const Text('Foto'),
        ),
      ],
      selected: {current},
      showSelectedIcon: false,
      onSelectionChanged: enabled
          ? (s) => _switch(context, ref, s.first)
          : null,
    );
  }
}
