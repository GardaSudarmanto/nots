import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/nots_ui.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/media/media.dart';
import '../../domain/date_mentions.dart';
import 'capture_controller.dart';
import 'capture_layout.dart';
import 'capture_mode.dart';
import 'capture_text_screen.dart';
import 'share_screen.dart';

/// Kompres + OCR pratinjau, lalu mulai sesi foto. False bila gambar tidak
/// bisa dibaca. Dipakai layar Foto dan share gambar (US-2.3, US-2.4).
Future<bool> loadPhotoIntoCapture(WidgetRef ref, Uint8List raw) async {
  final jpeg = await ref.read(imageCompressorProvider)(raw);
  if (jpeg == null) return false;
  final ocr = await ref.read(ocrServiceProvider).recognize(jpeg);
  ref.read(captureProvider.notifier).setPhoto(jpeg, ocr);
  return true;
}

/// Layar 3 — Tangkap: Foto (US-2.3). [initialImage] = gambar dari share.
class CapturePhotoScreen extends ConsumerStatefulWidget {
  const CapturePhotoScreen({this.initialImage, super.key});

  final Uint8List? initialImage;

  static const cameraKey = Key('photo.camera');
  static const galleryKey = Key('photo.gallery');
  static const previewKey = Key('photo.preview');
  static const textKey = Key('photo.text');
  static const dateCountKey = Key('photo.dateCount');
  static const emptyKey = Key('photo.empty');
  static const submitKey = Key('photo.submit');
  static const changeKey = Key('photo.change');
  static const manualKey = Key('photo.manual');

  static const emptyMessage =
      'Tidak ada teks yang terbaca. Coba foto lebih dekat atau ketik manual.';

  @override
  ConsumerState<CapturePhotoScreen> createState() => _CapturePhotoScreenState();
}

class _CapturePhotoScreenState extends ConsumerState<CapturePhotoScreen> {
  late final TextEditingController _text;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: ref.read(captureProvider).text);
    final initial = widget.initialImage;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load(initial));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(PhotoSource source) async {
    final Uint8List? raw;
    try {
      raw = await ref.read(photoPickerProvider).pick(source);
    } on Object {
      _snack('Kamera/galeri tidak bisa dibuka. Cek izin aplikasi.');
      return;
    }
    if (raw == null || !mounted) return;
    await _load(raw);
  }

  Future<void> _load(Uint8List raw) async {
    setState(() => _reading = true);
    var ok = false;
    try {
      ok = await loadPhotoIntoCapture(ref, raw);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _reading = false);
    if (!ok) {
      _snack('Gambar tidak bisa dibaca. Coba foto lain.');
      return;
    }
    _text.text = ref.read(captureProvider).text;
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final ok = await ref.read(captureProvider.notifier).analyze();
    ref.invalidate(quotaProvider);
    if (!ok || !mounted) return;
    await context.push(Routes.captureReview);
    if (!mounted) return;
    ref.read(captureProvider.notifier).backToEditing();
    // Teks hasil baca server bisa diedit lalu diekstrak ulang (FR-16).
    _text.text = ref.read(captureProvider).text;
  }

  void _cancelImport() {
    ref.read(captureProvider.notifier).reset();
    context.go(Routes.reminders);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(captureProvider);
    final analyzing = state.phase == CapturePhase.analyzing;
    final busy = analyzing || _reading;
    final photo = state.media;
    final fromShare = state.origin == CaptureOrigin.share;
    final quota = state.lastQuota ?? ref.watch(quotaProvider).value;
    final dates = countDateMentions(state.text);

    return CaptureScaffold(
      title: fromShare ? 'Dari galeri, jadi ingat.' : 'Ambil yang penting.',
      subtitle: fromShare
          ? null
          : 'Foto papan tulis, slide, atau tangkapan layar pengumuman tugas.',
      eyebrow: fromShare ? 'Bagikan ke NOTS' : null,
      topLabel: fromShare ? 'Bagikan → Konfirmasi' : 'Tangkap → Konfirmasi',
      busy: busy,
      header: fromShare
          ? const ShareNotice()
          : CaptureModeSegments(current: CaptureKind.photo, enabled: !busy),
      cta: analyzing
          ? const AnalyzingIndicator()
          : PrimaryCta(
              buttonKey: CapturePhotoScreen.submitKey,
              label: fromShare ? 'Lanjut ke konfirmasi' : 'Tinjau hasil',
              onPressed: state.canSubmit && !_reading ? _submit : null,
            ),
      secondary: fromShare
          ? TextButton(
              key: ShareScreen.cancelKey,
              onPressed: busy ? null : _cancelImport,
              child: const Text('Batalkan impor'),
            )
          : TextButton(
              key: CapturePhotoScreen.manualKey,
              onPressed: busy ? null : () => context.push(Routes.newTask),
              child: const Text('Isi manual saja'),
            ),
      children: [
        if (_reading)
          const _ReadingPhoto()
        else if (photo == null)
          _PickButtons(onPick: _pick)
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card + 4),
            child: Stack(
              children: [
                Container(
                  color: AppColors.textPrimary,
                  constraints: const BoxConstraints(
                    minHeight: 160,
                    maxHeight: 300,
                  ),
                  width: double.infinity,
                  child: Image.memory(
                    photo.bytes,
                    key: CapturePhotoScreen.previewKey,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 160,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 40,
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: AppSpacing.md,
                  bottom: AppSpacing.md,
                  child: Material(
                    color: AppColors.surface,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: CapturePhotoScreen.changeKey,
                      onTap: busy ? null : () => _pick(PhotoSource.gallery),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.refresh_rounded,
                              size: 18,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: AppSpacing.xs),
                            Text(
                              'Ganti foto',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (state.text.trim().isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.md),
              child: CaptureHint(
                key: CapturePhotoScreen.emptyKey,
                icon: Icons.image_not_supported_outlined,
                text: CapturePhotoScreen.emptyMessage,
              ),
            ),
          LabeledCard(
            label: 'Teks terpilih',
            trailing: state.text.trim().isEmpty
                ? null
                : Container(
                    key: CapturePhotoScreen.dateCountKey,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ai,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '$dates tanggal terdeteksi',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
            child: TextField(
              key: CapturePhotoScreen.textKey,
              controller: _text,
              enabled: !busy,
              minLines: 3,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              style: kSourceTextStyle,
              decoration: bareInput(
                helper: 'Perbaiki bila ada yang salah baca.',
                error: state.tooLong
                    ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                    : null,
              ),
              onChanged: ref.read(captureProvider.notifier).setText,
            ),
          ),
          if (quota != null) ...[
            const SizedBox(height: AppSpacing.sm),
            CaptureMeta(
              right: 'Sisa AI: ${quota.remaining}/${quota.limit} bulan ini',
            ),
          ],
        ],
        if (state.phase == CapturePhase.failed && state.failure != null) ...[
          const SizedBox(height: AppSpacing.lg),
          CaptureFailureCard(
            failure: state.failure!,
            onRetry: state.failure!.retryable ? _submit : null,
          ),
        ],
      ],
    );
  }
}

class _PickButtons extends StatelessWidget {
  const _PickButtons({required this.onPick});

  final void Function(PhotoSource) onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PickCard(
          key: CapturePhotoScreen.cameraKey,
          icon: Icons.photo_camera_outlined,
          title: 'Ambil foto',
          body: 'Papan tulis, slide, atau kertas pengumuman.',
          primary: true,
          onTap: () => onPick(PhotoSource.camera),
        ),
        const SizedBox(height: AppSpacing.md),
        _PickCard(
          key: CapturePhotoScreen.galleryKey,
          icon: Icons.photo_library_outlined,
          title: 'Pilih dari galeri',
          body: 'Tangkapan layar chat atau LMS.',
          onTap: () => onPick(PhotoSource.gallery),
        ),
      ],
    );
  }
}

class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
    this.primary = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      tone: primary ? SoftCardTone.ai : SoftCardTone.surface,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: primary ? AppColors.primary : AppColors.ai,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: primary ? AppColors.onPrimary : AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _ReadingPhoto extends StatelessWidget {
  const _ReadingPhoto();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: AppColors.ai,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: AppSpacing.md),
            Text('Membaca foto…'),
          ],
        ),
      ),
    );
  }
}
