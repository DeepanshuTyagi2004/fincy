/// Every route path of the app, so screens and tests never spell one twice.
abstract final class Routes {
  static const home = '/home';
  static const insights = '/insights';
  static const insightsPatterns = '/insights/patterns';
  static const insightsCompare = '/insights/compare';

  /// Save more: the monthly savings tips (#97, #99).
  static const saveMore = '/insights/save';

  /// The payments behind one Save more tip; `ids` is a comma list.
  static const savePayments = '/insights/save/payments';
  static String savePaymentsOf(List<int> ids) =>
      '$savePayments?ids=${ids.join(',')}';
  static const insightsHabits = '/insights/habits';

  /// Insights sub-screens (the money coach, #98).
  static const budgets = '/budgets';
  static const splits = '/splits';
  static String txn(int id) => '/txn/$id';

  /// Payments Fincy thinks belong together (#105): the suggestions, and one
  /// group with its payments.
  static const linked = '/linked';
  static const linkedGroup = '/linked/:id';
  static String linkedGroupOf(int id) => '/linked/$id';

  /// The full-screen month calendar (#106): `?m=YYYY-MM` is the month shown
  /// and `&d=DD` the day chosen in it. Both are optional.
  static const calendar = '/calendar';
  static String calendarOf(int year, int month, {int? day}) {
    final m = '$year-${month.toString().padLeft(2, '0')}';
    return day == null
        ? '$calendar?m=$m'
        : '$calendar?m=$m&d=${day.toString().padLeft(2, '0')}';
  }

  /// First-run screens that exist since milestone 1.
  static const onboarding = '/onboarding';
  static const onboardingSms = '/onboarding/sms';
  static const onboardingImport = '/onboarding/import';

  // Sign-in and the onboarding steps after it.
  static const signIn = '/signin';
  static const otp = '/otp';

  /// The code screen for a signed-in user confirming their own number.
  static const reverify = '/reverify';
  static const name = '/name';
  static const swipes = '/swipes';
  static const sms = '/sms';
  static const email = '/email';
  static const shortcuts = '/shortcuts';
  static const notif = '/notif';

  /// The payment-app notification access disclosure (Android only).
  static const notifAccess = '/notif-access';
  static const import = '/import';
  static const lock = '/lock';

  static const profile = '/profile';
  static const profileEdit = '/profile/edit';
  static const banks = '/banks';
  static const supportedBanks = '/banks/supported';

  /// The supported-banks screen as a first-run step.
  static const supportedBanksStep = '/banks-step';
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

  /// The all-transactions list filtered to payments Fincy is unsure about.
  static const transactionsUnsure = '/transactions?unsure=1';
  static const inbox = '/inbox';
  static const group = '/group/:id';
  static String groupOf(String id) => '/group/$id';
  static const person = '/person/:id';
  static String personOf(String id, {String? groupId}) =>
      groupId == null ? '/person/$id' : '/person/$id?group=$groupId';
  static const settle = '/settle/:id';
  static String settleOf(String id, {String? groupId}) =>
      groupId == null ? '/settle/$id' : '/settle/$id?group=$groupId';
  static const groupNew = '/groups/new';
  static const groupJoin = '/groups/join';
  static const groupInvite = '/group/:id/invite';
  static String groupInviteOf(String id) => '/group/$id/invite';
  static const splitNew = '/split/new';
  static const splitWait = '/split/wait';
  static const splitLimit = '/split/limit';
  static const paywall = '/paywall';
  static const trends = '/trends';
  static const recurring = '/recurring';
  static const terms = '/terms';
  static const add = '/add';
  static const budgetNew = '/budget/new';

  /// The UPI QR scanner. Opens without the app lock (`authRedirect`).
  static const scan = '/scan';
  static const scanGuide = '/scan-guide';
}
