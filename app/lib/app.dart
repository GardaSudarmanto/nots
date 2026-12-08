import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/env/flavor.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/capture/share_intake_host.dart';
import 'features/notifications/reminder_sync_host.dart';
import 'features/privacy/consent_host.dart';

final appConfigProvider = Provider<AppConfig>(
  (_) => throw UnimplementedError('appConfigProvider belum di-override'),
);

class NotsApp extends ConsumerWidget {
  const NotsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    return MaterialApp.router(
      title: config.flavor.appName,
      debugShowCheckedModeBanner: config.flavor.showDebugBanner,
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => ReminderSyncHost(
        child: ConsentHost(child: ShareIntakeHost(child: child!)),
      ),
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
