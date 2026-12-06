// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Fincy';

  @override
  String amountSpentLabel(String amount) {
    return 'minus $amount rupees';
  }

  @override
  String amountReceivedLabel(String amount) {
    return 'plus $amount rupees';
  }

  @override
  String amountLabel(String amount) {
    return '$amount rupees';
  }

  @override
  String get tabHome => 'Home';

  @override
  String get tabInsights => 'Insights';

  @override
  String get tabBudgets => 'Budgets';

  @override
  String get tabSplits => 'Splits';

  @override
  String get navNew => 'New';

  @override
  String get navClose => 'Close';

  @override
  String get chooserTitle => 'Split a recent payment';

  @override
  String get chooserSplit => 'Split';

  @override
  String get chooserAddExpense => 'Add expense';

  @override
  String get chooserUnknownPayee => 'Unknown payee';

  @override
  String chooserRecentLabel(String payee, String amount) {
    return '$payee, $amount';
  }

  @override
  String comingSoonTitle(String feature) {
    return '$feature is coming soon';
  }

  @override
  String get comingSoonBody =>
      'We are still building this. Everything else keeps working.';

  @override
  String get comingSoonClose => 'Close';

  @override
  String get transactionTitle => 'Transaction';

  @override
  String get freshStartNotice =>
      'Fincy could not open your saved data on this device, so it started fresh.';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get notFoundMessage => 'That screen does not exist.';

  @override
  String get notFoundAction => 'Go home';

  @override
  String get homeGreetingMorning => 'Good morning';

  @override
  String get homeGreetingAfternoon => 'Good afternoon';

  @override
  String get homeGreetingEvening => 'Good evening';

  @override
  String get homeLoading => 'Loading your transactions';

  @override
  String get homeErrorTitle => 'Could not load your transactions';

  @override
  String get homeErrorMessage =>
      'Something went wrong reading the data on this phone.';

  @override
  String get homeErrorRetry => 'Try again';

  @override
  String get homeEmptyTitle => 'No transactions yet';

  @override
  String get homeEmptyMessage =>
      'New bank messages show up here once Fincy has read them.';

  @override
  String get homeEmptyIos => 'SMS tracking on iPhone comes later.';

  @override
  String get homePermissionTitle => 'Allow SMS access';

  @override
  String get homePermissionMessage =>
      'Fincy reads your bank messages on this phone to find your transactions.';

  @override
  String get homePermissionAction => 'Allow SMS access';

  @override
  String get homeImportFailedTitle => 'Couldn\'t check new messages';

  @override
  String get homeImportFailedAction => 'Try again';

  @override
  String heroSpentLabel(String month) {
    return 'Spent in $month';
  }

  @override
  String heroReceivedLabel(String month) {
    return 'Received in $month';
  }

  @override
  String get heroSwapToReceived => 'Show received';

  @override
  String get heroSwapToSpent => 'Show spent';

  @override
  String heroLess(int percent, String month) {
    return '$percent% less than $month';
  }

  @override
  String heroMore(int percent, String month) {
    return '$percent% more than $month';
  }

  @override
  String heroSame(String month) {
    return 'Same as $month';
  }

  @override
  String get heroUnavailable => 'Could not read this month\'s total.';

  @override
  String get heroLoading => 'Loading this month\'s total.';

  @override
  String heroToReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions to review',
      one: '1 transaction to review',
    );
    return '$_temp0';
  }

  @override
  String get homeAdd => 'Add';

  @override
  String get homeSplit => 'Split';

  @override
  String get weekTitle => 'This week';

  @override
  String weekSummary(String amount, String day) {
    return '$amount spent · $day highest';
  }

  @override
  String get weekEmpty => 'Nothing spent this week yet';

  @override
  String get recentTitle => 'Recent';

  @override
  String get unknownPayee => 'Unknown payee';

  @override
  String get txnDirectionSpent => 'Spent';

  @override
  String get txnDirectionReceived => 'Received';

  @override
  String get txnDirectionReview => 'Needs review';

  @override
  String get txnWhen => 'When';

  @override
  String txnWhenValue(String date, String time) {
    return '$date, $time';
  }

  @override
  String get txnPaidFrom => 'Paid from';

  @override
  String get txnReceivedIn => 'Received in';

  @override
  String get txnAccount => 'Account';

  @override
  String txnBankAccount(String bank, String last4) {
    return '$bank ••$last4';
  }

  @override
  String get txnMethod => 'Method';

  @override
  String get methodUpi => 'UPI';

  @override
  String get methodCard => 'Card';

  @override
  String get methodOther => 'Other';

  @override
  String get txnSource => 'Source';

  @override
  String get txnSourceValue => 'Bank SMS, read on this phone';

  @override
  String txnPayeeThisMonth(String payee) {
    return '$payee this month';
  }

  @override
  String txnPayeeInMonth(String payee, String month) {
    return '$payee in $month';
  }

  @override
  String txnPayeeSummary(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$amount · $_temp0';
  }

  @override
  String get txnChangeCategory => 'Change category';

  @override
  String get txnSplitThis => 'Split this';

  @override
  String get txnNotFoundTitle => 'Transaction not found';

  @override
  String get txnNotFoundMessage => 'It may have been removed from this phone.';

  @override
  String recentSubtitle(String method, String when) {
    return '$method · $when';
  }

  @override
  String get insightsTabOverview => 'Overview';

  @override
  String get insightsTabSpent => 'Spent';

  @override
  String get insightsTabReceived => 'Received';

  @override
  String get insightsOverviewTitle => 'Spending overview';

  @override
  String get insightsCategoriesTitle =>
      'Categories arrive with the next update';

  @override
  String get insightsCategoriesMessage =>
      'Spending by category shows here once Fincy can sort your transactions.';

  @override
  String get insightsLoading => 'Adding up this month';

  @override
  String get insightsErrorTitle => 'Could not add up this month';

  @override
  String get insightsErrorMessage =>
      'Something went wrong reading the data on this phone.';

  @override
  String get budgetsEmptyTitle => 'Budgets are coming';

  @override
  String get budgetsEmptyMessage =>
      'Soon you will set a monthly limit for each category and see what is left. This arrives with the next update.';

  @override
  String get splitsEmptyTitle => 'Splits are coming';

  @override
  String get splitsEmptyMessage =>
      'Soon you will share an expense with friends and see who owes what. This arrives with the next update.';

  @override
  String get debugMenuTitle => 'Debug menu';

  @override
  String get debugLoadSamples => 'Load sample SMS';

  @override
  String get debugLoading => 'Loading sample messages';

  @override
  String get debugError => 'Could not load the sample messages';

  @override
  String get debugReportTitle => 'Ingest report';

  @override
  String get debugReportParsed => 'Parsed';

  @override
  String get debugReportDuplicates => 'Duplicates';

  @override
  String get debugReportNonFinancial => 'Not financial';

  @override
  String get debugReportRejected => 'Rejected';

  @override
  String get debugReportUnknown => 'Unknown format';

  @override
  String get welcomeTitle => 'Welcome to Fincy';

  @override
  String get welcomeBody =>
      'Fincy turns your bank messages into a clear picture of your money. Your messages stay on your phone.';

  @override
  String get welcomeContinue => 'Continue';

  @override
  String get disclosureTitle => 'Read bank messages on this phone';

  @override
  String get disclosureReads =>
      'Fincy reads bank and payment SMS on this phone to track your spending.';

  @override
  String get disclosureIgnores =>
      'It ignores personal messages and one-time passwords (OTPs).';

  @override
  String get disclosureStays =>
      'The text of your messages never leaves your phone.';

  @override
  String get disclosureLeaves =>
      'Transaction details, never message text, may later leave your phone for sync and backup. A category for a UPI ID is shared only if you opt in.';

  @override
  String get disclosureAllow => 'Allow SMS access';

  @override
  String get disclosureNotNow => 'Not now';

  @override
  String get disclosureDeclined =>
      'SMS access was not granted. You can try again, or continue without it.';

  @override
  String get disclosurePermanent =>
      'Android will not show the prompt again. Open settings to allow SMS access.';

  @override
  String get disclosureOpenSettings => 'Open settings';

  @override
  String get disclosureFailed => 'Could not ask for SMS access. Try again.';

  @override
  String get importTitleRunning => 'Reading your messages';

  @override
  String get importTitleDone => 'Import finished';

  @override
  String importProgress(int scanned, int parsed) {
    final intl.NumberFormat scannedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scannedString = scannedNumberFormat.format(scanned);
    final intl.NumberFormat parsedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String parsedString = parsedNumberFormat.format(parsed);

    String _temp0 = intl.Intl.pluralLogic(
      scanned,
      locale: localeName,
      other: '$scannedString messages',
      one: '1 message',
    );
    String _temp1 = intl.Intl.pluralLogic(
      parsed,
      locale: localeName,
      other: '$parsedString payments',
      one: '1 payment',
    );
    return 'Checked $_temp0 · Found $_temp1';
  }

  @override
  String get importHint =>
      'You can leave this screen. The import keeps running while Fincy is open.';

  @override
  String get importContinue => 'Continue to Home';

  @override
  String get importFailedTitle => 'Import stopped';

  @override
  String get importFailedMessage =>
      'Something went wrong while reading your messages. What was saved is kept, and Fincy tries again next time you open it.';

  @override
  String get importRetry => 'Try again';

  @override
  String get importPermissionTitle => 'SMS access is off';

  @override
  String get importPermissionMessage =>
      'Fincy cannot read your bank messages without SMS access. What was already imported is kept.';

  @override
  String get startupErrorTitle => 'Fincy could not start';

  @override
  String get startupErrorMessage =>
      'Something went wrong while opening your data. Your saved data is not deleted.';

  @override
  String get startupErrorRetry => 'Try again';

  @override
  String get startupKeyErrorTitle => 'Fincy can\'t unlock your data';

  @override
  String get startupKeyErrorMessage =>
      'Your phone\'s secure storage didn\'t respond. Unlock your phone, then try again. Your saved data is not deleted.';

  @override
  String get startupStartFresh => 'Start fresh';

  @override
  String get startFreshConfirmTitle => 'Start fresh?';

  @override
  String get startFreshConfirmMessage =>
      'Fincy will start with an empty ledger. Your current data can\'t be opened again. Transactions from SMS are imported again where your phone allows it.';

  @override
  String get lockedUnlock => 'Unlock with Premium';

  @override
  String get cancel => 'Cancel';

  @override
  String get paywallTitle => 'Fincy Premium';

  @override
  String get paywallBack => 'Back';

  @override
  String paywallYearly(String price) {
    return 'Yearly $price · Save 33%';
  }

  @override
  String get paywallYearlyNote => 'Billed once a year';

  @override
  String paywallMonthly(String price) {
    return 'Monthly $price';
  }

  @override
  String get paywallMonthlyNote => 'Billed every month';

  @override
  String get paywallFeatureHistory => 'History beyond 3 months';

  @override
  String get paywallFeatureTrends => 'Trends, cash flow and year view';

  @override
  String get paywallFeatureBudgets => 'Per-category budgets and savings goals';

  @override
  String get paywallFeatureRecurring => 'Recurring and subscription detection';

  @override
  String get paywallFeatureAlerts => 'Unusual-spend alerts';

  @override
  String get paywallFeatureSplits => 'Unlimited splits';

  @override
  String get paywallFeatureCategories => 'Custom categories';

  @override
  String get paywallFeatureExport => 'CSV and PDF export';

  @override
  String get paywallStartTrial => 'Start 7-day free trial';

  @override
  String get paywallRestore => 'Restore purchases';

  @override
  String get paywallFootnote => 'Cancel anytime in your store account.';

  @override
  String get paywallFallbackNote =>
      'The store did not give prices. Standard prices are shown.';

  @override
  String get paywallPending => 'Waiting for the store.';

  @override
  String get paywallVerifying => 'Confirming your purchase.';

  @override
  String get paywallSuccess => 'Premium is on.';

  @override
  String get paywallCancelled => 'Purchase cancelled. You were not charged.';

  @override
  String get paywallError =>
      'The purchase did not go through. Try again, or restore purchases.';

  @override
  String get paywallOwned => 'This purchase belongs to another Fincy account.';

  @override
  String get paywallDone => 'Done';

  @override
  String get insightsViewAll => 'View all';

  @override
  String get trendsTitle => 'Trends';

  @override
  String get trendsLockedTitle => 'Trends are on Premium';

  @override
  String get trendsLockedBenefit =>
      'See a year of spending and your cash flow month by month.';

  @override
  String get trendsSpentInYear => 'Spent in the last 12 months';

  @override
  String get trendsEachMonth => 'Spent each month';

  @override
  String get trendsBarsLabel => 'Spent each month for the last 12 months';

  @override
  String trendsCashFlow(String month) {
    return 'Cash flow in $month';
  }

  @override
  String get trendsMoneyIn => 'Money in';

  @override
  String get trendsMoneyOut => 'Money out';

  @override
  String get trendsLeftOver => 'Left over';

  @override
  String get trendsLoading => 'Loading your trends';

  @override
  String get trendsErrorTitle => 'Could not load trends';

  @override
  String get trendsErrorMessage =>
      'Your payments are safe. Try again in a moment.';

  @override
  String get recurringTitle => 'Recurring';

  @override
  String get recurringLockedTitle => 'Recurring payments are on Premium';

  @override
  String get recurringLockedBenefit =>
      'Fincy spots subscriptions and tells you what renews next.';

  @override
  String get recurringEveryMonth => 'Every month';

  @override
  String recurringFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subscriptions found',
      one: '1 subscription found',
    );
    return '$_temp0';
  }

  @override
  String recurringNext(String date) {
    return 'Next $date';
  }

  @override
  String get recurringEmptyTitle => 'No recurring payments yet';

  @override
  String get recurringEmptyMessage =>
      'Fincy needs the same payment in 3 different months to spot it.';

  @override
  String get recurringLoading => 'Looking for recurring payments';

  @override
  String get recurringErrorTitle => 'Could not load recurring payments';

  @override
  String get recurringErrorMessage =>
      'Your payments are safe. Try again in a moment.';

  @override
  String get paywallAccountLinkMissing =>
      'The store did not link this purchase to your Fincy account. You have not lost it: contact support and we will sort it out.';
}
