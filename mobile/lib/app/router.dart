import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'auth/auth_redirect.dart';
import 'auth/auth_state.dart';
import 'mask_amounts.dart';
import 'push.dart';
import 'routes.dart';
import 'scan_to_pay.dart';

import '../features/add/add_expense_page.dart';
import '../features/auth/otp_page.dart';
import '../features/auth/sign_in_page.dart';
import '../features/banks/supported_banks_page.dart';
import '../features/budgets/budget_detail_page.dart';
import '../features/budgets/budget_edit_page.dart';
import '../features/budgets/budget_new_page.dart';
import '../features/budgets/budgets_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/home/home_page.dart';
import '../features/inbox/inbox_page.dart';
import '../features/insights/category_page.dart';
import '../features/insights/compare_page.dart';
import '../features/insights/habits_page.dart';
import '../features/insights/insights_page.dart';
import '../features/insights/patterns_page.dart';
import '../features/insights/save_more_page.dart';
import '../features/balance/balance_checks_page.dart';
import '../features/statement/statement_import_page.dart';
import '../features/linked/linked_group_page.dart';
import '../features/linked/linked_review_page.dart';
import '../features/sorting/just_paid_page.dart';
import '../features/today/today_page.dart';
import '../features/linked/linked_suggestions_page.dart';
import '../features/lock/lock_page.dart';
import '../features/onboarding/email_page.dart';
import '../features/onboarding/import_page.dart';
import '../features/onboarding/name_page.dart';
import '../features/onboarding/notifications_page.dart';
import '../features/onboarding/shortcuts_page.dart';
import '../features/onboarding/swipes_page.dart';
import '../features/onboarding/notif_access_page.dart';
import '../features/onboarding/sms_disclosure_page.dart';
import '../features/onboarding/welcome_page.dart';
import '../features/premium/paywall_page.dart';
import '../features/scan/gesture_guide_page.dart';
import '../features/scan/scan_page.dart';
import '../features/premium/terms_page.dart';
import '../features/premium/recurring_page.dart';
import '../features/premium/trends_category_page.dart';
import '../features/premium/trends_page.dart';
import '../features/profile/data_pages.dart';
import '../features/profile/edit_profile_page.dart';
import '../features/profile/list_pages.dart';
import '../features/profile/profile_providers.dart' show DeleteOutcome;
import '../features/profile/profile_page.dart';
import '../features/profile/account_deleted_page.dart';
import '../features/profile/settings_pages.dart';
import '../features/shell/fade_through_branches.dart';
import '../features/shell/not_found_page.dart';
import '../features/shell/shell_page.dart';
import '../features/splits/countdown_page.dart';
import '../features/splits/group_page.dart';
import '../features/splits/invites_card.dart';
import '../features/splits/splits_overview.dart';
import '../features/splits/limit_page.dart';
import '../features/splits/new_group_page.dart';
import '../features/splits/new_split_page.dart';
import '../features/splits/person_page.dart';
import '../features/splits/settle_page.dart';
import '../features/splits/splits_page.dart';
import '../widgets/container_transform.dart';
import '../features/transaction/transaction_page.dart';
import '../features/transactions/transaction_filter.dart';
import '../features/transactions/transactions_page.dart';

/// Sends the scan routes to Home while Scan to pay is switched off (#92, #94),
/// so a typed, restored or launched `/scan` never shows the scanner.
String? _scanOffRedirect(BuildContext context, GoRouterState state) =>
    ProviderScope.containerOf(context).read(scanToPayAvailableProvider)
    ? null
    : Routes.home;

/// Sends `/settings/scan` to Home while Scan to pay is switched off: its row is
/// hidden, but a typed or restored location must not show the section.
String? _scanSectionOffRedirect(BuildContext context, GoRouterState state) =>
    state.pathParameters['section'] == SettingsSections.scan
    ? _scanOffRedirect(context, state)
    : null;

/// The app's routes: four tabs in a shell that keeps each tab's state, and
/// the transaction detail pushed above the shell, and the onboarding screens
/// (welcome, SMS disclosure, import progress). A first run starts on
/// `/onboarding`.
///
/// With [auth], routes follow the auth state ([authRedirect]); without it
/// every route is open, which the screens' tests rely on.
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
    GoRoute(
      path: Routes.reverify,
      builder: (_, _) => const OtpPage(reverify: true),
    ),
    GoRoute(path: Routes.name, builder: (_, _) => const NamePage()),
    GoRoute(path: Routes.swipes, builder: (_, _) => const SwipesPage()),
    GoRoute(
      path: Routes.sms,
      builder: (_, _) => const SmsDisclosurePage(step: OnboardingStep.sms),
    ),
    GoRoute(
      path: Routes.supportedBanksStep,
      builder: (_, _) => const SupportedBanksPage(step: OnboardingStep.banks),
    ),
    GoRoute(path: Routes.email, builder: (_, _) => const EmailPage()),
    GoRoute(
      path: Routes.notifAccess,
      builder: (_, _) =>
          const NotifAccessPage(step: OnboardingStep.notifAccess),
    ),
    GoRoute(path: Routes.shortcuts, builder: (_, _) => const ShortcutsPage()),
    GoRoute(path: Routes.notif, builder: (_, _) => const NotificationsPage()),
    GoRoute(
      path: Routes.import,
      builder: (_, _) => const ImportPage(step: OnboardingStep.import),
    ),
    GoRoute(path: Routes.lock, builder: (_, _) => const LockPage()),
    GoRoute(path: Routes.profile, builder: (_, _) => const ProfilePage()),
    GoRoute(
      path: Routes.profileEdit,
      builder: (_, _) => const EditProfilePage(),
    ),
    GoRoute(path: Routes.banks, builder: (_, _) => const BanksPage()),
    GoRoute(
      path: Routes.supportedBanks,
      builder: (_, _) => const SupportedBanksPage(),
    ),
    GoRoute(path: Routes.settings, builder: (_, _) => const SettingsPage()),
    GoRoute(
      path: Routes.settingsSection,
      redirect: _scanSectionOffRedirect,
      builder: (_, state) =>
          SettingsSectionPage(section: state.pathParameters['section']!),
    ),
    GoRoute(path: Routes.year, builder: (_, _) => const YearPage()),
    GoRoute(path: Routes.milestones, builder: (_, _) => const MilestonesPage()),
    GoRoute(path: Routes.rules, builder: (_, _) => const RulesPage()),
    GoRoute(path: Routes.invite, builder: (_, _) => const InvitePage()),
    GoRoute(path: Routes.upi, builder: (_, _) => const UpiPage()),
    GoRoute(path: Routes.language, builder: (_, _) => const LanguagePage()),
    GoRoute(path: Routes.help, builder: (_, _) => const HelpPage()),
    GoRoute(
      path: Routes.helpTopic,
      builder: (_, state) => HelpTopicPage(
        topic: int.tryParse(state.pathParameters['topic']!) ?? -1,
      ),
    ),
    GoRoute(
      path: Routes.accountDeleted,
      builder: (_, state) => AccountDeletedPage(
        outcome:
            DeleteOutcome.values
                .asNameMap()[state.uri.queryParameters['outcome']] ??
            DeleteOutcome.deleted,
      ),
    ),
    GoRoute(
      path: Routes.transactions,
      builder: (_, state) => TransactionsPage(
        focusSearch: state.extra == true,
        initial: TransactionFilter.fromQuery(state.uri.queryParameters),
      ),
    ),
    GoRoute(
      path: Routes.calendar,
      builder: (_, state) {
        final m = RegExp(
          r'^(?!0000)(\d{4})-(0[1-9]|1[0-2])$',
        ).firstMatch(state.uri.queryParameters['m'] ?? '');
        return CalendarPage(
          year: m == null ? null : int.parse(m[1]!),
          month: m == null ? null : int.parse(m[2]!),
          day: int.tryParse(state.uri.queryParameters['d'] ?? ''),
        );
      },
    ),
    GoRoute(path: Routes.saveMore, builder: (_, _) => const SaveMorePage()),
    GoRoute(path: Routes.inbox, builder: (_, _) => const InboxPage()),
    GoRoute(
      path: Routes.insightsPatterns,
      builder: (_, _) => const PatternsPage(),
    ),
    GoRoute(path: Routes.paywall, builder: (_, _) => const PaywallPage()),
    GoRoute(
      path: Routes.insightsCompare,
      builder: (_, state) => ComparePage(
        month: switch (int.tryParse(state.uri.queryParameters['month'] ?? '')) {
          null => null,
          final m => DateTime.utc(0, m),
        },
      ),
    ),
    GoRoute(path: Routes.insightsHabits, builder: (_, _) => const HabitsPage()),
    GoRoute(
      path: Routes.insightsCategory,
      builder: (_, state) =>
          CategoryPage(sliceKey: state.uri.queryParameters['key'] ?? ''),
    ),
    GoRoute(path: Routes.trends, builder: (_, _) => const TrendsPage()),
    GoRoute(
      path: Routes.trendsCategory,
      builder: (_, state) => TrendsCategoryPage(
        category: state.uri.queryParameters['key'] ?? '',
        month: int.tryParse(state.uri.queryParameters['month'] ?? ''),
      ),
    ),
    GoRoute(path: Routes.recurring, builder: (_, _) => const RecurringPage()),
    GoRoute(
      path: '${Routes.recurring}/item',
      builder: (_, state) =>
          RecurringItemPage(itemKey: state.uri.queryParameters['key'] ?? ''),
    ),
    GoRoute(path: Routes.terms, builder: (_, _) => const TermsPage()),
    StatefulShellRoute(
      builder: (context, state, shell) => ShellPage(navigationShell: shell),
      navigatorContainerBuilder: (context, shell, children) =>
          FadeThroughBranches(index: shell.currentIndex, children: children),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              // Hide amounts on Home (Settings) applies to Home only.
              builder: (_, _) => const AmountMaskScope(child: HomePage()),
            ),
          ],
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
            GoRoute(
              path: '/splits',
              builder: (_, _) => const PushPermissionAsk(child: SplitsPage()),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: Routes.scan,
      redirect: _scanOffRedirect,
      builder: (_, _) => const ScanPage(),
    ),
    GoRoute(
      path: Routes.scanGuide,
      redirect: _scanOffRedirect,
      builder: (_, _) => const GestureGuidePage(),
    ),
    GoRoute(
      path: Routes.add,
      builder: (_, state) => AddExpensePage(
        prefill: AddPrefill.fromQuery(state.uri.queryParameters),
      ),
    ),
    GoRoute(
      path: Routes.budgetNew,
      builder: (_, state) => BudgetNewPage(
        category: state.uri.queryParameters['category'],
        customId: int.tryParse(state.uri.queryParameters['custom'] ?? ''),
      ),
    ),
    GoRoute(
      path: Routes.budgetDetailPath,
      builder: (_, state) => BudgetDetailPage(
        category: state.uri.queryParameters['category'],
        customId: int.tryParse(state.uri.queryParameters['custom'] ?? ''),
      ),
    ),
    GoRoute(
      path: Routes.budgetEditPath,
      builder: (_, state) =>
          BudgetEditPage(category: state.uri.queryParameters['category']),
    ),
    GoRoute(
      path: Routes.balanceChecks,
      builder: (_, _) => const BalanceChecksPage(),
    ),
    GoRoute(
      path: Routes.statementImport,
      builder: (_, _) => const StatementImportPage(),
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
    GoRoute(
      path: Routes.splitsOverview,
      builder: (_, _) => const SplitsOverviewPage(),
    ),
    GoRoute(path: Routes.invites, builder: (_, _) => const InvitesPage()),
    GoRoute(
      path: Routes.justPaid,
      builder: (_, state) => JustPaidPage(
        questionKey: state.uri.queryParameters['q'],
        period: Routes.periodOf(state.uri),
        also: Routes.alsoOf(state.uri),
      ),
    ),
    GoRoute(
      path: Routes.today,
      builder: (_, state) =>
          TodayPage(startId: state.extra is int ? state.extra! as int : null),
    ),
    GoRoute(path: Routes.splitWait, builder: (_, _) => const CountdownPage()),
    GoRoute(path: Routes.splitLimit, builder: (_, _) => const LimitPage()),
    GoRoute(
      path: Routes.linked,
      builder: (_, _) => const LinkedSuggestionsPage(),
    ),
    // Before `:id`, so `review` is not read as a group id.
    GoRoute(
      path: Routes.linkedReview,
      builder: (_, _) => const LinkedReviewPage(),
    ),
    GoRoute(
      path: Routes.linkedGroup,
      redirect: (context, state) =>
          int.tryParse(state.pathParameters['id']!) == null ? '/home' : null,
      builder: (_, state) =>
          LinkedGroupPage(id: int.parse(state.pathParameters['id']!)),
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
