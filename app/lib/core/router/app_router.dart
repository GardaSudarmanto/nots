import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth/auth_providers.dart';
import '../../domain/app_user.dart';
import '../../features/capture/capture_photo_screen.dart';
import '../../features/capture/capture_text_screen.dart';
import '../../features/capture/capture_voice_screen.dart';
import '../../features/capture/review_screen.dart';
import '../../features/capture/share_screen.dart';
import '../../features/create/create_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/onboarding/welcome_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/battery_guide_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/home_shell.dart';
import '../../features/tasks/task_detail_screen.dart';
import '../../features/tasks/task_form_screen.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Jembatan Riverpod → Listenable agar GoRouter mengevaluasi ulang redirect
  // saat status login berubah.
  final authListenable = ValueNotifier<AsyncValue<AppUser?>>(
    const AsyncLoading(),
  );
  ref
    ..listen(
      authStateProvider,
      (_, next) => authListenable.value = next,
      fireImmediately: true,
    )
    ..onDispose(authListenable.dispose);

  final router = GoRouter(
    initialLocation: Routes.reminders,
    refreshListenable: authListenable,
    redirect: (_, state) =>
        authRedirect(authListenable.value, state.matchedLocation),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      // Urutan penting: /tasks/new harus sebelum /tasks/:id.
      GoRoute(path: Routes.newTask, builder: (_, _) => const TaskFormScreen()),
      GoRoute(
        path: Routes.captureText,
        builder: (_, _) => const CaptureTextScreen(),
      ),
      GoRoute(
        path: Routes.capturePhoto,
        builder: (_, state) => CapturePhotoScreen(
          initialImage: state.extra is Uint8List
              ? state.extra! as Uint8List
              : null,
        ),
      ),
      GoRoute(path: Routes.share, builder: (_, _) => const ShareScreen()),
      GoRoute(
        path: Routes.captureVoice,
        builder: (_, _) => const CaptureVoiceScreen(),
      ),
      GoRoute(path: Routes.search, builder: (_, _) => const SearchScreen()),
      GoRoute(
        path: Routes.batteryGuide,
        builder: (_, _) => const BatteryGuideScreen(),
      ),
      GoRoute(
        path: Routes.captureReview,
        builder: (_, _) => const ReviewScreen(),
      ),
      GoRoute(
        path: '/tasks/:id',
        builder: (_, state) =>
            TaskDetailScreen(taskId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, state) =>
                TaskFormScreen(taskId: state.pathParameters['id']),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.reminders,
                builder: (_, _) => const RemindersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.create,
                builder: (_, _) => const CreateScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
