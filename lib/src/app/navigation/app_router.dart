import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/bootstrap/presentation/bootstrap_page.dart';
import '../../features/checkin/presentation/daily_checkin_page.dart';
import '../../features/feedback/presentation/action_feedback_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/interrupt/presentation/daytime_interrupt_page.dart';
import '../../features/insights/presentation/insights_page.dart';
import '../../features/onboarding/presentation/onboarding_page.dart';
import '../../features/onboarding/presentation/vacuum_mode_page.dart';
import '../../features/restructure/presentation/restructure_hub_page.dart';
import '../../features/restructure/presentation/restructure_morning_page.dart';
import '../../features/restructure/presentation/restructure_setup_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/selfie/presentation/selfie_capture_page.dart';
import '../../features/selfie/presentation/selfie_history_page.dart';
import '../../features/sos/presentation/sos_page.dart';
import '../../features/vacuum/presentation/vacuum_focus_page.dart';
import '../state/app_controller.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  // Observe the controller instance, not every ChangeNotifier notification.
  // refreshListenable updates redirects without recreating the route stack.
  final controller = ref.watch(appControllerProvider.notifier);

  final router = GoRouter(
    initialLocation: AppRoutes.bootstrap,
    refreshListenable: controller,
    redirect: (context, state) {
      final location = state.uri.path;

      if (controller.isInitializing) {
        return location == AppRoutes.bootstrap ? null : AppRoutes.bootstrap;
      }

      if (controller.hasInitializationError) {
        return location == AppRoutes.bootstrap ? null : AppRoutes.bootstrap;
      }

      if (location == AppRoutes.bootstrap) {
        return controller.hasCompletedInitialRestructure
            ? AppRoutes.home
            : AppRoutes.onboarding;
      }

      // 首次重构未完成前，也允许进入晨间挖掘、晚间综合与日间观察，
      // 这样"晨间 → 白天 → 晚间"能在同一次重构里连续发生。
      const unlockedBeforeSetup = {
        AppRoutes.onboarding,
        AppRoutes.vacuumMode,
        AppRoutes.vacuumFocus,
        AppRoutes.restructureMorning,
        AppRoutes.restructureSetup,
        AppRoutes.daytimeInterrupt,
        AppRoutes.restructureHub,
        AppRoutes.actionFeedback,
      };

      if (!controller.hasCompletedInitialRestructure &&
          !unlockedBeforeSetup.contains(location)) {
        return AppRoutes.onboarding;
      }

      if (controller.hasCompletedInitialRestructure &&
          (location == AppRoutes.bootstrap ||
              location == AppRoutes.onboarding)) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.bootstrap,
        builder: (context, state) => const BootstrapPage(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: AppRoutes.vacuumMode,
        builder: (context, state) => const VacuumModePage(),
      ),
      GoRoute(
        path: AppRoutes.vacuumFocus,
        builder: (context, state) => const VacuumFocusPage(),
      ),
      GoRoute(
        path: AppRoutes.restructureMorning,
        builder: (context, state) => const RestructureMorningPage(),
      ),
      GoRoute(
        path: AppRoutes.restructureSetup,
        builder: (context, state) => RestructureSetupPage(
          prefillFromLastAnswers: state.uri.queryParameters['mode'] == 'edit',
        ),
      ),
      GoRoute(
        path: AppRoutes.dailyCheckin,
        builder: (context, state) => const DailyCheckinPage(),
      ),
      GoRoute(
        path: AppRoutes.daytimeInterrupt,
        builder: (context, state) => DaytimeInterruptPage(
          initialPromptId: state.uri.queryParameters['prompt'],
        ),
      ),
      GoRoute(
        path: AppRoutes.actionFeedback,
        builder: (context, state) => const ActionFeedbackPage(),
      ),
      GoRoute(
        path: AppRoutes.sos,
        builder: (context, state) => const SosPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.restructureHub,
        builder: (context, state) => const RestructureHubPage(),
      ),
      GoRoute(
        path: AppRoutes.insights,
        builder: (context, state) => const InsightsPage(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.selfies,
        builder: (context, state) => const SelfieHistoryPage(),
      ),
      GoRoute(
        path: AppRoutes.selfieCapture,
        builder: (context, state) => const SelfieCapturePage(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
