import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'auth/auth_redirect.dart';
import 'auth/auth_state.dart';
import 'routes.dart';

import '../features/auth/otp_page.dart';
import '../features/auth/sign_in_page.dart';
import '../features/budgets/budgets_page.dart';
import '../features/home/home_page.dart';
import '../features/insights/insights_page.dart';
import '../features/lock/lock_page.dart';
import '../features/onboarding/import_page.dart';
import '../features/onboarding/name_page.dart';
import '../features/onboarding/notifications_page.dart';
import '../features/onboarding/shortcuts_page.dart';
import '../features/onboarding/swipes_page.dart';
import '../features/onboarding/sms_disclosure_page.dart';
import '../features/onboarding/welcome_page.dart';
import '../features/shell/fade_through_branches.dart';
import '../features/shell/not_found_page.dart';
import '../features/shell/placeholder_page.dart';
import '../features/shell/shell_page.dart';
import '../features/splits/splits_page.dart';
import '../features/transaction/container_transform.dart';
import '../features/transaction/transaction_page.dart';

/// The app's routes: four tabs in a shell that keeps each tab's state, and
/// the transaction detail pushed above the shell, and the onboarding screens
/// (welcome, SMS disclosure, import progress). A first run starts on
/// `/onboarding`.
///
/// With [auth], routes follow the auth state ([authRedirect]); without it
/// every route is open, which the screens' tests rely on. The other routes of
/// [Routes.placeholders] show a [PlaceholderPage] until their screen exists.
GoRouter createRouter({
  String initialLocation = Routes.home,
  AuthRouting? auth,
}) => GoRouter(
  initialLocation: initialLocation,
  refreshListenable: auth,
  redirect: auth == null
      ? null
      : (context, state) => authRedirect(auth.current, state.matchedLocation),
  errorBuilder: (_, _) => const NotFoundPage(),
  routes: [
    GoRoute(path: Routes.signIn, builder: (_, _) => const SignInPage()),
    GoRoute(path: Routes.otp, builder: (_, _) => const OtpPage()),
    GoRoute(path: Routes.name, builder: (_, _) => const NamePage()),
    GoRoute(path: Routes.swipes, builder: (_, _) => const SwipesPage()),
    GoRoute(
      path: Routes.sms,
      builder: (_, _) => const SmsDisclosurePage(step: OnboardingStep.sms),
    ),
    GoRoute(path: Routes.shortcuts, builder: (_, _) => const ShortcutsPage()),
    GoRoute(path: Routes.notif, builder: (_, _) => const NotificationsPage()),
    GoRoute(
      path: Routes.import,
      builder: (_, _) => const ImportPage(step: OnboardingStep.import),
    ),
    GoRoute(path: Routes.lock, builder: (_, _) => const LockPage()),
    for (final path in Routes.placeholders)
      GoRoute(
        path: path,
        builder: (_, _) => PlaceholderPage(path: path),
      ),
    StatefulShellRoute(
      builder: (context, state, shell) => ShellPage(navigationShell: shell),
      navigatorContainerBuilder: (context, shell, children) =>
          FadeThroughBranches(index: shell.currentIndex, children: children),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/home', builder: (_, _) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/insights', builder: (_, _) => const InsightsPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/budgets', builder: (_, _) => const BudgetsPage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/splits', builder: (_, _) => const SplitsPage()),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/onboarding',
      builder: (_, _) => const WelcomePage(),
      routes: [
        GoRoute(path: 'sms', builder: (_, _) => const SmsDisclosurePage()),
        GoRoute(path: 'import', builder: (_, _) => const ImportPage()),
      ],
    ),
    GoRoute(
      path: '/txn/:id',
      redirect: (context, state) =>
          int.tryParse(state.pathParameters['id']!) == null ? '/home' : null,
      pageBuilder: (context, state) => containerTransformPage(
        key: state.pageKey,
        origin: state.extra as Rect?,
        reduced: MediaQuery.disableAnimationsOf(context),
        child: TransactionPage(id: int.parse(state.pathParameters['id']!)),
      ),
    ),
  ],
);
