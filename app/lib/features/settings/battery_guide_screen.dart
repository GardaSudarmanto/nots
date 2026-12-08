import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/device/battery.dart';
import '../../domain/battery_tips.dart';

/// US-1.3: langkah spesifik merek + tombol ke pengaturan baterai.
class BatteryGuideScreen extends ConsumerStatefulWidget {
  const BatteryGuideScreen({super.key});

  static const batteryButtonKey = Key('battery.open');
  static const autostartButtonKey = Key('battery.autostart');

  @override
  ConsumerState<BatteryGuideScreen> createState() => _BatteryGuideState();
}

class _BatteryGuideState extends ConsumerState<BatteryGuideScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Kembali dari pengaturan sistem → baca ulang status.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(batteryStatusProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(batteryStatusProvider).value;
    final guide = ref.read(batteryGuideProvider);
    final tips = tipsFor(status?.brand ?? '');
    final theme = Theme.of(context);

    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    final steps = [...tips.steps, ...kGenericBatterySteps];

    return Scaffold(
      appBar: AppBar(title: const Text('Agar pengingat tidak telat')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            tips.aggressive
                ? 'HP ${tips.brand} sering menghentikan aplikasi di latar '
                      'belakang untuk menghemat baterai, sehingga pengingat '
                      'bisa telat atau tidak muncul.'
                : 'Beberapa HP membatasi aplikasi di latar belakang untuk '
                      'menghemat baterai. Pastikan NOTS tidak dibatasi.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (status != null)
            Card(
              color: status.unrestricted ? AppColors.ai : null,
              child: ListTile(
                leading: Icon(
                  status.unrestricted
                      ? Icons.check_circle_rounded
                      : Icons.battery_alert_rounded,
                  color: status.unrestricted
                      ? AppColors.primary
                      : AppColors.warning,
                ),
                title: Text(
                  status.unrestricted
                      ? 'Optimasi baterai: NOTS tidak dibatasi'
                      : 'Optimasi baterai: NOTS masih dibatasi',
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Text('Langkah-langkah', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: AppColors.ai,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: Text(step)),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: BatteryGuideScreen.batteryButtonKey,
            icon: const Icon(Icons.battery_saver_rounded),
            label: const Text('Buka pengaturan baterai'),
            onPressed: () async {
              if (!await guide.openBatterySettings()) {
                toast('Tidak bisa membuka pengaturan. Buka manual, ya.');
              }
            },
          ),
          if (tips.hasAutostart) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: BatteryGuideScreen.autostartButtonKey,
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Buka "Mulai otomatis"'),
              onPressed: () async {
                if (!await guide.openAutostartSettings()) {
                  toast(
                    'Menu ini tidak ditemukan di HP-mu. Ikuti langkah di atas.',
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
