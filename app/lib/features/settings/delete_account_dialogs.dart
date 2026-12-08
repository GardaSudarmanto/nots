import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'settings_controllers.dart';

/// Kata yang diketik di konfirmasi kedua (sama dengan server, docs/07).
const kDeleteConfirmWord = 'HAPUS';

abstract final class DeleteAccountKeys {
  static const continueButton = Key('delete.continue');
  static const confirmField = Key('delete.field');
  static const confirmButton = Key('delete.confirm');
}

/// US-1.4: konfirmasi dua kali, lalu hapus.
Future<void> confirmAndDeleteAccount(
  BuildContext context,
  WidgetRef ref,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final first = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
      title: const Text('Hapus akun NOTS?'),
      content: const Text(
        'Semua tugas, pengingat, teks/foto/suara tangkapan, dan akunmu akan '
        'dihapus permanen dari server. Pengingat di HP ini juga dibatalkan. '
        'Ini tidak bisa dibatalkan.\n\n'
        'Mau simpan salinan dulu? Pakai "Ekspor data saya".',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        TextButton(
          key: DeleteAccountKeys.continueButton,
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Lanjut'),
        ),
      ],
    ),
  );
  if (!(first ?? false) || !context.mounted) return;

  final second = await showDialog<bool>(
    context: context,
    builder: (_) => const _TypeToConfirmDialog(),
  );
  if (!(second ?? false)) return;

  final error = await ref.read(accountOpsProvider.notifier).deleteAccount();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(error ?? 'Akun dan semua datamu sudah dihapus.')),
    );
}

class _TypeToConfirmDialog extends StatefulWidget {
  const _TypeToConfirmDialog();

  @override
  State<_TypeToConfirmDialog> createState() => _TypeToConfirmDialogState();
}

class _TypeToConfirmDialogState extends State<_TypeToConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _ok => _controller.text.trim() == kDeleteConfirmWord;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Konfirmasi terakhir'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ketik $kDeleteConfirmWord untuk menghapus akun.'),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: DeleteAccountKeys.confirmField,
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: kDeleteConfirmWord),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: DeleteAccountKeys.confirmButton,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _ok ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Hapus permanen'),
        ),
      ],
    );
  }
}
