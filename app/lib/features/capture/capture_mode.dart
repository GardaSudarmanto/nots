import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/widgets/nots_ui.dart';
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
    return PillSegments<CaptureKind>(
      segments: [
        PillSegment(
          value: CaptureKind.text,
          icon: Icons.notes_rounded,
          label: 'Teks',
          key: keyFor(CaptureKind.text),
        ),
        PillSegment(
          value: CaptureKind.voice,
          icon: Icons.mic_none_rounded,
          label: 'Suara',
          key: keyFor(CaptureKind.voice),
        ),
        PillSegment(
          value: CaptureKind.photo,
          icon: Icons.photo_camera_outlined,
          label: 'Foto',
          key: keyFor(CaptureKind.photo),
        ),
      ],
      selected: current,
      onChanged: enabled ? (k) => _switch(context, ref, k) : null,
    );
  }
}
