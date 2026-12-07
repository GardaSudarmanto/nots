import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../data/extraction/extraction_repository.dart';
import '../../data/media/media.dart';
import '../../domain/date_mentions.dart';
import 'capture_controller.dart';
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

  void _switchToText() {
    ref.read(captureProvider.notifier).reset();
    context.pushReplacement(Routes.captureText);
  }

  void _cancelImport() {
    ref.read(captureProvider.notifier).reset();
    context.go(Routes.reminders);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(captureProvider);
    final theme = Theme.of(context);
    final analyzing = state.phase == CapturePhase.analyzing;
    final busy = analyzing || _reading;
    final photo = state.photo;
    final fromShare = state.origin == CaptureOrigin.share;
    final quota = state.lastQuota ?? ref.watch(quotaProvider).value;
    final dates = countDateMentions(state.text);

    return Scaffold(
      appBar: AppBar(
        title: Text(fromShare ? 'Dibagikan ke NOTS' : 'Tangkap tugas'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fromShare)
                const ShareNotice()
              else
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.content_paste_rounded),
                      label: Text('Teks'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.mic_none_rounded),
                      label: Text('Suara'),
                      enabled: false,
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: Icon(Icons.photo_camera_outlined),
                      label: Text('Foto'),
                    ),
                  ],
                  selected: const {2},
                  showSelectedIcon: false,
                  onSelectionChanged: busy
                      ? null
                      : (s) {
                          if (s.first == 0) _switchToText();
                        },
                ),
              const SizedBox(height: AppSpacing.lg),
              if (_reading)
                const _ReadingPhoto()
              else if (photo == null)
                _PickButtons(onPick: _pick)
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: Image.memory(
                      photo.jpeg,
                      key: CapturePhotoScreen.previewKey,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox(
                        height: 120,
                        child: Center(
                          child: Icon(Icons.broken_image_outlined, size: 40),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (state.text.trim().isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.md),
                    child: CaptureHint(
                      key: CapturePhotoScreen.emptyKey,
                      icon: Icons.image_not_supported_outlined,
                      text: CapturePhotoScreen.emptyMessage,
                    ),
                  )
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      key: CapturePhotoScreen.dateCountKey,
                      avatar: const Icon(Icons.event_rounded, size: 18),
                      label: Text('$dates tanggal terdeteksi'),
                    ),
                  ),
                TextField(
                  key: CapturePhotoScreen.textKey,
                  controller: _text,
                  enabled: !busy,
                  minLines: 4,
                  maxLines: 10,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: 'Teks terdeteksi',
                    alignLabelWithHint: true,
                    helperText: 'Perbaiki bila ada yang salah baca.',
                    errorText: state.tooLong
                        ? 'Terlalu panjang, potong bagian yang berisi tugas saja.'
                        : null,
                  ),
                  onChanged: ref.read(captureProvider.notifier).setText,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    TextButton.icon(
                      key: CapturePhotoScreen.changeKey,
                      onPressed: busy ? null : () => _pick(PhotoSource.gallery),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Ganti foto'),
                    ),
                    const Spacer(),
                    if (quota != null)
                      Text(
                        'Sisa AI: ${quota.remaining}/${quota.limit} bulan ini',
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              const CaptureHint(
                icon: Icons.verified_user_outlined,
                text: 'Belum jadi pengingat sebelum kamu cek & setujui di langkah berikutnya.',
              ),
              if (state.phase == CapturePhase.failed &&
                  state.failure != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CaptureFailureCard(
                  failure: state.failure!,
                  onRetry: state.failure!.retryable ? _submit : null,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (analyzing)
                const AnalyzingIndicator()
              else
                FilledButton.icon(
                  key: CapturePhotoScreen.submitKey,
                  onPressed: state.canSubmit && !_reading ? _submit : null,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    fromShare ? 'Lanjut ke konfirmasi' : 'Tinjau hasil',
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              if (fromShare)
                TextButton(
                  key: ShareScreen.cancelKey,
                  onPressed: busy ? null : _cancelImport,
                  child: const Text('Batalkan impor'),
                )
              else
                TextButton(
                  key: CapturePhotoScreen.manualKey,
                  onPressed: busy ? null : () => context.push(Routes.newTask),
                  child: const Text('Isi manual saja'),
                ),
            ],
          ),
        ),
      ),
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
        Text(
          'Foto papan tulis, slide, atau tangkapan layar pengumuman tugas.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          key: CapturePhotoScreen.cameraKey,
          onPressed: () => onPick(PhotoSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Ambil foto'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          key: CapturePhotoScreen.galleryKey,
          onPressed: () => onPick(PhotoSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Pilih dari galeri'),
        ),
      ],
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
