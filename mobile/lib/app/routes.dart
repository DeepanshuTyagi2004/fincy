import 'package:fincy_engine/fincy_engine.dart' show Direction, Paise;

import 'format.dart';

/// Every route path of the app, so screens and tests never spell one twice.
abstract final class Routes {
  static const home = '/home';
  static const insights = '/insights';
  static const insightsPatterns = '/insights/patterns';
  static const insightsCompare = '/insights/compare';

  /// Compare on one month against the month before it.
  static String insightsCompareOf(int year, int month) =>
      '$insightsCompare?month=${year * 12 + month}';

  /// Save more: the monthly savings tips (#97, #99).
  static const saveMore = '/insights/save';

  static const insightsHabits = '/insights/habits';

  /// Insights sub-screens (the money coach, #98).
  static const budgets = '/budgets';
  static const splits = '/splits';

  /// The Just paid questions, full size.
  static const justPaid = '/just-paid';
  static String justPaidOf(String questionKey) =>
      Uri(path: justPaid, queryParameters: {'q': questionKey}).toString();

  /// The Full view of one period's questions: `?from=YYYY-MM-DD&to=YYYY-MM-DD`,
  /// IST days, `to` exclusive (the month warning, #156). A `toUtc` that is not
  /// an IST day start (an end like "now") is rounded up to the next IST day
  /// start, so the route's period still covers every payment of [p]. [also], a
  /// second span, goes in `from2` and `to2`.
  static String justPaidIn(
    ({DateTime fromUtc, DateTime toUtc}) p, [
    ({DateTime fromUtc, DateTime toUtc})? also,
  ]) => Uri(
    path: justPaid,
    queryParameters: {
      'from': _istDay(p.fromUtc),
      'to': _istDay(p.toUtc, roundUp: true),
      if (also != null) ...{
        'from2': _istDay(also.fromUtc),
        'to2': _istDay(also.toUtc, roundUp: true),
      },
    },
  ).toString();

  /// The period in [uri]'s `from` and `to`, or null (the normal Home window)
  /// when either is missing, not a real date, or the span is empty.
  static ({DateTime fromUtc, DateTime toUtc})? periodOf(Uri uri) =>
      _spanOf(uri, 'from', 'to');

  /// The second span in [uri]'s `from2` and `to2`, by the same rules.
  static ({DateTime fromUtc, DateTime toUtc})? alsoOf(Uri uri) =>
      _spanOf(uri, 'from2', 'to2');

  static ({DateTime fromUtc, DateTime toUtc})? _spanOf(
    Uri uri,
    String fromKey,
    String toKey,
  ) {
    final from = _parseIstDay(uri.queryParameters[fromKey]);
    final to = _parseIstDay(uri.queryParameters[toKey]);
    if (from == null || to == null || !to.isAfter(from)) return null;
    return (fromUtc: from, toUtc: to);
  }

  static String _istDay(DateTime utc, {bool roundUp = false}) {
    var ist = istNow(utc);
    final partDay =
        ist.hour != 0 ||
        ist.minute != 0 ||
        ist.second != 0 ||
        ist.millisecond != 0 ||
        ist.microsecond != 0;
    if (roundUp && partDay) {
      ist = DateTime.utc(ist.year, ist.month, ist.day + 1);
    }
    final month = ist.month.toString().padLeft(2, '0');
    final day = ist.day.toString().padLeft(2, '0');
    return '${ist.year.toString().padLeft(4, '0')}-$month-$day';
  }

  static final _day = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  static DateTime? _parseIstDay(String? text) {
    final m = text == null ? null : _day.firstMatch(text);
    if (m == null) return null;
    final y = int.parse(m[1]!);
    final mo = int.parse(m[2]!);
    final d = int.parse(m[3]!);
    // A day that rolls over (31 Feb) is not a date.
    final check = DateTime.utc(y, mo, d);
    if (check.year != y || check.month != mo || check.day != d) return null;
    return istDayStartUtc(y, mo, d);
  }

  /// Today's payments, full size; `extra` is the payment id to start at.
  static const today = '/today';
  static String txn(int id) => '/txn/$id';

  /// Payments Fincy thinks belong together (#105): the suggestions, and one
  /// group with its payments.
  static const linked = '/linked';
  static const linkedReview = '/linked/review';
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

  /// Shown once after a deletion; open while signed out.
  static const accountDeleted = '/account-deleted';

  /// The farewell for [outcome], a `DeleteOutcome` name.
  static String accountDeletedAs(String outcome) =>
      '$accountDeleted?outcome=$outcome';
  static const helpTopic = '/help/:topic';
  static String helpTopicOf(int topic) => '/help/$topic';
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

  /// The transactions list opened on a chart's own slice (#106). [from] and
  /// [to] are IST days (both included; only the date counts), [weekday] is 1
  /// (Monday) to 7, [band] 0 to 11 (two hours each from 06:00 IST), and
  /// [spentOnly] hides money received; [receivedOnly] shows only that. [merchantId], else [payee] (as Top
  /// spends names it), keeps one group's payments. [filters] are extra query
  /// parameters (the Compare filters, see `insightQuery`). [unsureOnly] keeps
  /// the payments Fincy is unsure about and [needsReviewOnly] those waiting
  /// for review, the rows behind the Home counts (#121). [ids] keeps exactly
  /// those payments (the ones a habit, pattern or Save more card counted) and
  /// [title] is the card's name shown on the chip. [sub] keeps one
  /// subcategory, or with '' the payments with none.
  static String transactionsFiltered({
    DateTime? from,
    DateTime? to,
    String? category,
    String? sub,
    int? weekday,
    int? band,
    bool spentOnly = false,
    bool receivedOnly = false,
    String? merchantId,
    String? payee,
    Map<String, String> filters = const {},
    bool unsureOnly = false,
    bool needsReviewOnly = false,
    Iterable<int>? ids,
    String? title,
  }) {
    String day(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    final query = {
      if (from != null) 'from': day(from),
      if (to != null) 'to': day(to),
      'category': ?category,
      'sub': ?sub,
      if (weekday != null) 'weekday': '$weekday',
      if (band != null) 'band': '$band',
      if (spentOnly) 'dir': 'spent' else if (receivedOnly) 'dir': 'received',
      if (unsureOnly) 'unsure': '1',
      if (needsReviewOnly) 'review': '1',
      if (merchantId != null) 'merchant': merchantId else 'payee': ?payee,
      if (ids != null) 'ids': ids.join(','),
      'title': ?title,
      ...filters,
    };
    return Uri(
      path: transactions,
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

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
  static const splitsOverview = '/splits/overview';
  static const invites = '/splits/invites';
  static const splitNew = '/split/new';
  static const splitWait = '/split/wait';
  static const splitLimit = '/split/limit';
  static const paywall = '/paywall';
  static const trends = '/trends';

  /// One category in Trends, starting on [year] and [month].
  static const trendsCategory = '/trends/category';
  static String trendsCategoryOf(
    String key, {
    required int year,
    required int month,
  }) => Uri(
    path: trendsCategory,
    queryParameters: {'key': key, 'month': '${year * 12 + month}'},
  ).toString();

  /// One slice of this month's spending; [key] is its category, or '' for
  /// the smaller ones gathered as "other".
  static const insightsCategory = '/insights/category';
  static String insightsCategoryOf(String key) =>
      Uri(path: insightsCategory, queryParameters: {'key': key}).toString();
  static const recurring = '/recurring';
  static String recurringItem(String key) =>
      Uri(path: '$recurring/item', queryParameters: {'key': key}).toString();
  static const terms = '/terms';
  static const add = '/add';

  /// Add opened on a known gap: [direction] (`dir` in|out), [amount] (paise),
  /// the UTC instant [at] (millis) and the bank account it belongs to. An
  /// unknown direction leaves `dir` out.
  static String addPrefilled({
    required Direction direction,
    required Paise amount,
    required DateTime at,
    String? bank,
    String? accountLast4,
  }) => Uri(
    path: add,
    queryParameters: {
      if (direction == Direction.credit) 'dir': 'in',
      if (direction == Direction.debit) 'dir': 'out',
      'amount': '${amount.value}',
      'at': '${at.millisecondsSinceEpoch}',
      'bank': ?bank,
      'acct': ?accountLast4,
    },
  ).toString();
  static const budgetNew = '/budget/new';

  /// [budgetNew] with [category] picked, or editing the custom budget [custom].
  static String budgetNewFor(String? category, {int? custom}) => custom != null
      ? '$budgetNew?custom=$custom'
      : category == null
      ? budgetNew
      : '$budgetNew?category=${Uri.encodeQueryComponent(category)}';

  static const budgetDetailPath = '/budget/detail';
  static const budgetEditPath = '/budget/edit';

  /// One budget's page: a custom one by id, else the monthly one of its
  /// category (none for the overall budget).
  static String budgetDetail(({String? category, int? custom}) ref) =>
      _budget(budgetDetailPath, ref);

  /// Changes the monthly limit of a category or the overall budget.
  static String budgetEdit(String? category) =>
      _budget(budgetEditPath, (category: category, custom: null));

  static String _budget(String path, ({String? category, int? custom}) ref) =>
      ref.custom != null
      ? '$path?custom=${ref.custom}'
      : ref.category == null
      ? path
      : '$path?category=${Uri.encodeQueryComponent(ref.category!)}';

  /// The newest open balance gap, with Add it, Not now and Import statement.
  static const balanceChecks = '/balance-checks';

  /// Pick a bank statement PDF and add the payments Fincy is missing.
  static const statementImport = '/import-statement';

  /// The UPI QR scanner. Opens without the app lock (`authRedirect`).
  static const scan = '/scan';
  static const scanGuide = '/scan-guide';
}
