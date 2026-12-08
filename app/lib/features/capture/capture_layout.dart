import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/routes.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/nots_ui.dart';
import 'capture_controller.dart';

/// Kerangka layar Tangkap (mockup): bilah ← · TANGKAP → KONFIRMASI · ✕,
/// judul besar, isi bergulir, lalu catatan AI + CTA pil di bawah.
class CaptureScaffold extends ConsumerWidget {
  const CaptureScaffold({
    required this.title,
    required this.children,
    this.subtitle,
    this.eyebrow,
    this.header,
    this.footnote =
        'Belum menjadi pengingat sampai kamu mengonfirmasi di langkah '
        'berikutnya.',
    this.cta,
    this.secondary,
    this.busy = false,
    this.topLabel = 'Tangkap → Konfirmasi',
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;

  /// Di antara judul dan isi (mis. segmen Teks/Suara/Foto).
  final Widget? header;
  final List<Widget> children;
  final String? footnote;
  final Widget? cta;
  final Widget? secondary;
  final bool busy;
  final String topLabel;

  static const closeKey = Key('capture.close');

  void _close(BuildContext context, WidgetRef ref) {
    ref.read(captureProvider.notifier).reset();
    context.go(Routes.reminders);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: FlowTopBar(
        label: topLabel,
        onClose: busy ? null : () => _close(context, ref),
        closeTooltip: 'Tutup',
        key: const Key('capture.topBar'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ScreenTitle(title, subtitle: subtitle, eyebrow: eyebrow),
                    if (header != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      header!,
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    ...children,
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (footnote != null) ...[
                    AiFootnote(footnote!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  ?cta,
                  ?secondary,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris meta kecil di bawah kartu: kiri teks, kanan sisa kuota AI.
class CaptureMeta extends StatelessWidget {
  const CaptureMeta({this.left, this.right, super.key});

  final String? left;
  final String? right;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 12.5);
    return Row(
      children: [
        if (left != null) Expanded(child: Text(left!, style: style)),
        if (left == null) const Spacer(),
        if (right != null) Text(right!, style: style),
      ],
    );
  }
}

/// Kartu mint berlabel kapital + ikon AI (mis. "TEKS SUMBER").
class AiSourceCard extends StatelessWidget {
  const AiSourceCard({
    required this.label,
    required this.child,
    this.trailing,
    super.key,
  });

  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      tone: SoftCardTone.ai,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: SmallCapsLabel(label, color: AppColors.primary)),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

/// Kartu putih berlabel kapital (mis. "TRANSKRIPSI", "TEKS TERPILIH").
class LabeledCard extends StatelessWidget {
  const LabeledCard({
    required this.label,
    required this.child,
    this.trailing,
    super.key,
  });

  final String label;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: SmallCapsLabel(label)),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }
}

/// Dekorasi TextField tanpa bingkai untuk dipakai di dalam kartu.
InputDecoration bareInput({String? hint, String? error, String? helper}) =>
    InputDecoration(
      hintText: hint,
      errorText: error,
      helperText: helper,
      filled: false,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
    );

/// Gaya teks besar di dalam kartu sumber.
const kSourceTextStyle = TextStyle(
  fontSize: 18,
  height: 1.45,
  fontWeight: FontWeight.w600,
  color: AppColors.textPrimary,
  letterSpacing: -0.2,
);
