import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Komponen visual bersama NOTS (mockup v1): label kapital berjarak,
/// tombol lingkaran, judul besar, CTA pil, catatan AI, dan kartu lembut.

/// Label kecil kapital berjarak, mis. "TEKS SUMBER".
class SmallCapsLabel extends StatelessWidget {
  const SmallCapsLabel(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
        color: color ?? AppColors.textSecondary,
      ),
    );
  }
}

/// Tombol ikon bulat berlatar putih dengan garis tepi tipis (← / ✕).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: kMinTouchTarget,
      child: Center(
        child: Material(
          color: AppColors.surface,
          shape: const CircleBorder(side: BorderSide(color: AppColors.outline)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Tooltip(
              message: tooltip,
              child: SizedBox.square(
                dimension: size,
                child: Icon(icon, size: 20, color: AppColors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bilah atas alur Tangkap: ← · "TANGKAP → KONFIRMASI" · ✕.
class FlowTopBar extends StatelessWidget implements PreferredSizeWidget {
  const FlowTopBar({
    this.label = 'Tangkap → Konfirmasi',
    this.onBack,
    this.onClose,
    this.backTooltip = 'Kembali',
    this.closeTooltip = 'Tutup',
    super.key,
  });

  final String label;
  final VoidCallback? onBack;
  final VoidCallback? onClose;
  final String backTooltip;
  final String closeTooltip;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    final back = onBack ?? (nav.canPop() ? nav.maybePop : null);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: preferredSize.height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              if (back != null)
                CircleIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: backTooltip,
                  onPressed: back,
                )
              else
                const SizedBox(width: kMinTouchTarget),
              Expanded(
                child: Center(
                  child: SmallCapsLabel(label, color: AppColors.primary),
                ),
              ),
              if (onClose != null)
                CircleIconButton(
                  icon: Icons.close_rounded,
                  tooltip: closeTooltip,
                  onPressed: onClose,
                )
              else
                const SizedBox(width: kMinTouchTarget),
            ],
          ),
        ),
      ),
    );
  }
}

/// Judul besar + subjudul abu (mis. "Ada tugas apa?").
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {this.subtitle, this.eyebrow, super.key});

  final String title;
  final String? subtitle;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          SmallCapsLabel(eyebrow!, color: AppColors.primary),
          const SizedBox(height: AppSpacing.sm),
        ],
        Text(title, style: theme.textTheme.headlineLarge),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(subtitle!, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}

/// Tombol utama penuh lebar berbentuk pil dengan panah "→".
///
/// [buttonKey] dipasang pada [FilledButton] di dalamnya, agar test bisa
/// membaca `onPressed` tombol aslinya.
class PrimaryCta extends StatelessWidget {
  const PrimaryCta({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon = Icons.arrow_forward_rounded,
    this.buttonKey,
    super.key,
  });

  final Key? buttonKey;

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton(
        key: buttonKey,
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.onPrimary,
                  semanticsLabel: 'Memproses',
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (icon != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(icon, size: 20),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Ikon kilau dalam lingkaran mint — penanda bagian yang dibantu AI.
class AiBadge extends StatelessWidget {
  const AiBadge({this.size = 28, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.ai,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        size: size * 0.55,
        color: AppColors.primary,
      ),
    );
  }
}

/// Catatan kecil di atas CTA: "Belum menjadi pengingat sampai…".
class AiFootnote extends StatelessWidget {
  const AiFootnote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AiBadge(size: 22),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}

enum SoftCardTone { surface, ai, primary }

/// Kartu sudut besar: putih (default), mint (AI), atau teal gelap.
class SoftCard extends StatelessWidget {
  const SoftCard({
    required this.child,
    this.tone = SoftCardTone.surface,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    super.key,
  });

  final Widget child;
  final SoftCardTone tone;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = switch (tone) {
      SoftCardTone.surface => (AppColors.surface, AppColors.outline),
      SoftCardTone.ai => (AppColors.ai, AppColors.aiOutline),
      SoftCardTone.primary => (AppColors.primary, AppColors.primary),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Satu opsi pada [PillSegments].
class PillSegment<T> {
  const PillSegment({
    required this.value,
    required this.label,
    required this.icon,
    this.key,
  });

  final T value;
  final String label;
  final IconData icon;
  final Key? key;
}

/// Kontrol segmen berbentuk pil: lintasan abu, segmen terpilih putih.
class PillSegments<T> extends StatelessWidget {
  const PillSegments({
    required this.segments,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<PillSegment<T>> segments;
  final T selected;

  /// null = nonaktif.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.track,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          for (final s in segments)
            Expanded(
              child: _Segment(
                key: s.key,
                segment: s,
                selected: s.value == selected,
                onTap: onChanged == null ? null : () => onChanged!(s.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final PillSegment<T> segment;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textPrimary : AppColors.textSecondary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.surface : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppColors.outline : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(segment.icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(
                  segment.label,
                  style: TextStyle(
                    fontSize: AppTypeScale.bodySmall,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lingkaran inisial (avatar profil di beranda).
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({required this.name, this.size = 44, super.key});

  final String? name;
  final double size;

  static String initialsOf(String? name) {
    final parts = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final second = parts.length > 1 ? parts[1].characters.first : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          color: AppColors.onPrimary,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}
