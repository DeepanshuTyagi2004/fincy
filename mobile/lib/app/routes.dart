/// Every route path of the app, so screens and tests never spell one twice.
abstract final class Routes {
  static const home = '/home';
  static const insights = '/insights';
  static const budgets = '/budgets';
  static const splits = '/splits';
  static String txn(int id) => '/txn/$id';

  /// First-run screens that exist since milestone 1.
  static const onboarding = '/onboarding';
  static const onboardingSms = '/onboarding/sms';
  static const onboardingImport = '/onboarding/import';

  // Sign-in and the onboarding steps after it.
  static const signIn = '/signin';
  static const otp = '/otp';
  static const name = '/name';
  static const swipes = '/swipes';
  static const sms = '/sms';
  static const shortcuts = '/shortcuts';
  static const notif = '/notif';
  static const import = '/import';
  static const lock = '/lock';

  static const profile = '/profile';
  static const profileEdit = '/profile/edit';
  static const banks = '/banks';
  static const settings = '/settings';
  static const settingsSection = '/settings/:section';
  static String settingsOf(String section) => '/settings/$section';
  static const year = '/year';
  static const milestones = '/milestones';
  static const rules = '/rules';
  static const invite = '/invite';
  static const upi = '/upi';
  static const language = '/language';
  static const help = '/help';
  static const transactions = '/transactions';
  static const inbox = '/inbox';
  static const group = '/group/:id';
  static String groupOf(String id) => '/group/$id';
  static const person = '/person/:id';
  static String personOf(String id) => '/person/$id';
  static const settle = '/settle/:id';
  static String settleOf(String id) => '/settle/$id';
  static const paywall = '/paywall';
  static const trends = '/trends';
  static const recurring = '/recurring';
  static const budgetNew = '/budget/new';

  /// The routes Wave B screens replace; each shows a placeholder until then.
  static const placeholders = [
    signIn,
    otp,
    name,
    swipes,
    sms,
    shortcuts,
    notif,
    import,
    lock,
    profile,
    profileEdit,
    banks,
    settings,
    settingsSection,
    year,
    milestones,
    rules,
    invite,
    upi,
    language,
    help,
    transactions,
    inbox,
    group,
    person,
    settle,
    paywall,
    trends,
    recurring,
    budgetNew,
  ];
}
