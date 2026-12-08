import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/env/links.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/clock.dart';
import '../../data/account/account_repository.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/prefs/app_prefs.dart';
import '../../data/tasks/task_providers.dart';
import '../../domain/consent.dart';

/// Menjaga `users/{uid}.consents` sesuai versi kebijakan (docs/10 §2):
/// - Persetujuan dicentang di layar Selamat Datang → disalin ke profil
///   begitu backend membuat dokumennya.
/// - Akun lama / kebijakan berubah versi → dialog persetujuan ulang.
class ConsentHost extends ConsumerStatefulWidget {
  const ConsentHost({required this.child, super.key});

  final Widget child;

  static const agreeKey = Key('consent.agree');
  static const signOutKey = Key('consent.signOut');

  @override
  ConsumerState<ConsentHost> createState() => _ConsentHostState();
}

class _ConsentHostState extends ConsumerState<ConsentHost> {
  bool _dialogOpen = false;
  String? _syncedFor;

  void _onConsents(Consents? consents) {
    final uid = ref.read(currentUidProvider);
    // null = profil belum dibuat backend → tunggu snapshot berikutnya.
    if (uid == null || consents == null || consents.acceptedCurrent) return;
    final prefs = ref.read(appPrefsProvider);
    if (prefs.acceptedPrivacyVersion == kPrivacyVersion) {
      if (_syncedFor == uid) return;
      _syncedFor = uid;
      unawaited(_accept(uid));
    } else if (!_dialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask(uid));
    }
  }

  Future<void> _accept(String uid) async {
    try {
      await ref
          .read(accountRepositoryProvider)
          .acceptPrivacy(uid, at: ref.read(clockProvider)());
    } on Object catch (e) {
      _syncedFor = null;
      debugPrint('Simpan persetujuan gagal: $e');
    }
  }

  Future<void> _ask(String uid) async {
    final navContext = ref
        .read(routerProvider)
        .routerDelegate
        .navigatorKey
        .currentContext;
    if (_dialogOpen || navContext == null || !mounted) return;
    _dialogOpen = true;
    final agreed = await showDialog<bool>(
      context: navContext,
      barrierDismissible: false,
      builder: (context) => const _ConsentDialog(),
    );
    _dialogOpen = false;
    if (!mounted || ref.read(currentUidProvider) != uid) return;
    if (agreed ?? false) {
      await ref
          .read(appPrefsProvider)
          .setAcceptedPrivacyVersion(kPrivacyVersion);
      _syncedFor = uid;
      await _accept(uid);
    } else {
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(consentsProvider, (_, next) {
      if (next.hasValue) _onConsents(next.value);
    });
    return widget.child;
  }
}

class _ConsentDialog extends StatelessWidget {
  const _ConsentDialog();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('Kebijakan Privasi NOTS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sebelum lanjut, baca dan setujui Syarat & Kebijakan Privasi. '
              'Isinya: data apa yang kami simpan, bahwa teks/foto/suara yang '
              'kamu kirim diproses penyedia AI, dan cara menghapus akun.',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => launchUrl(
                    SiteLinks.privacy,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Kebijakan Privasi'),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    SiteLinks.terms,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Syarat'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            key: ConsentHost.signOutKey,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keluar'),
          ),
          FilledButton(
            key: ConsentHost.agreeKey,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Setuju'),
          ),
        ],
      ),
    );
  }
}
