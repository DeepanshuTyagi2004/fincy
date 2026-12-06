import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../features/budgets/budgets_page.dart';
import '../features/home/home_page.dart';
import '../features/insights/insights_page.dart';
import '../features/onboarding/import_page.dart';
import '../features/onboarding/sms_disclosure_page.dart';
import '../features/onboarding/welcome_page.dart';
import '../features/shell/fade_through_branches.dart';
import '../features/shell/not_found_page.dart';
import '../features/shell/shell_page.dart';
import '../features/splits/splits_page.dart';
import '../features/transaction/container_transform.dart';
import '../features/transaction/transaction_page.dart';

/// The app's routes: four tabs in a shell that keeps each tab's state, and
/// the transaction detail pushed above the shell, and the onboarding screens
/// (welcome, SMS disclosure, import progress). A first run starts on
/// `/onboarding`.
GoRouter createRouter({String initialLocation = '/home'}) => GoRouter(
  initialLocation: initialLocation,
  errorBuilder: (_, _) => const NotFoundPage(),
  routes: [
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
