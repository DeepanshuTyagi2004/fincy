import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'auth/auth_redirect.dart';
import 'routes.dart';

import '../features/budgets/budgets_page.dart';
import '../features/home/home_page.dart';
import '../features/insights/insights_page.dart';
import '../features/onboarding/import_page.dart';
import '../features/onboarding/sms_disclosure_page.dart';
import '../features/onboarding/welcome_page.dart';
import '../features/shell/fade_through_branches.dart';
import '../features/shell/not_found_page.dart';
import '../features/shell/placeholder_page.dart';
import '../features/shell/shell_page.dart';
import '../features/splits/countdown_page.dart';
import '../features/splits/group_page.dart';
import '../features/splits/limit_page.dart';
import '../features/splits/new_group_page.dart';
import '../features/splits/new_split_page.dart';
import '../features/splits/person_page.dart';
import '../features/splits/settle_page.dart';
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
      path: Routes.group,
      builder: (_, state) => GroupPage(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: Routes.person,
      builder: (_, state) => PersonPage(
        id: state.pathParameters['id']!,
        groupId: state.uri.queryParameters['group'],
      ),
    ),
    GoRoute(
      path: Routes.settle,
      builder: (_, state) => SettlePage(
        id: state.pathParameters['id']!,
        groupId: state.uri.queryParameters['group'],
      ),
    ),
    GoRoute(
      path: Routes.splitNew,
      builder: (_, state) => NewSplitPage(
        args: state.extra is SplitNewArgs
            ? state.extra! as SplitNewArgs
            : const SplitNewArgs(),
      ),
    ),
    GoRoute(path: Routes.groupNew, builder: (_, _) => const NewGroupPage()),
    GoRoute(path: Routes.splitWait, builder: (_, _) => const CountdownPage()),
    GoRoute(path: Routes.splitLimit, builder: (_, _) => const LimitPage()),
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
