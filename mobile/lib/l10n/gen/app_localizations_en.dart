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
  String get splitsEmptyTitle => 'No splits yet';

  @override
  String get splitsEmptyMessage =>
      'Split a bill with friends and see who owes what here.';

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
  String get splitsAdd => 'New split';

  @override
  String get splitsBack => 'Back';

  @override
  String get splitsLoading => 'Loading your splits';

  @override
  String get splitsErrorTitle => 'Could not load your splits';

  @override
  String get splitsErrorMessage => 'Check your connection and try again.';

  @override
  String get splitsErrorRetry => 'Try again';

  @override
  String get splitsEmptyAction => 'Split a bill';

  @override
  String get splitsGetBack => 'You get back';

  @override
  String get splitsYouOwe => 'You owe';

  @override
  String get splitsGroups => 'Groups';

  @override
  String get splitsPeople => 'People';

  @override
  String splitsMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get splitsSettled => 'Settled';

  @override
  String get splitsOwesYou => 'Owes you';

  @override
  String get splitsYouOweThem => 'You owe';

  @override
  String get splitsNotOnFincy => 'Not on Fincy yet';

  @override
  String get splitsMembers => 'Members';

  @override
  String get splitsExpenses => 'Expenses';

  @override
  String get splitsSettledUp => 'Settled up';

  @override
  String get splitsAllSettled => 'All settled';

  @override
  String splitsYouPaid(String date) {
    return 'You paid · $date';
  }

  @override
  String splitsPaidBy(String name, String date) {
    return '$name paid · $date';
  }

  @override
  String get splitsExpenseFallback => 'Shared expense';

  @override
  String get splitsNoExpenses => 'No expenses in this group yet.';

  @override
  String get splitsGroupSplit => 'Split a bill';

  @override
  String get splitsNotFoundTitle => 'Not found';

  @override
  String get splitsNotFoundMessage =>
      'This group or person is not available any more.';

  @override
  String get splitsBalanceTitle => 'Balance';

  @override
  String splitsOwesYouAmount(String name, String amount) {
    return '$name owes you $amount';
  }

  @override
  String splitsYouOweAmount(String name, String amount) {
    return 'You owe $name $amount';
  }

  @override
  String get splitsSettleUp => 'Settle up';

  @override
  String get splitsHistory => 'History';

  @override
  String splitsPendingPhone(String phone) {
    return 'Not on Fincy yet · $phone';
  }

  @override
  String splitsSettledWith(String name) {
    return 'You are settled up with $name.';
  }

  @override
  String splitsSettleTitle(String name) {
    return 'Settle up with $name';
  }

  @override
  String get splitsReceiving => 'Receiving';

  @override
  String get splitsPaying => 'Paying';

  @override
  String get splitsAmount => 'Amount';

  @override
  String get splitsRecordReceived => 'Record a payment I received';

  @override
  String get splitsPayUpi => 'Pay via UPI';

  @override
  String get splitsRecordPaid => 'Record a payment';

  @override
  String get splitsUpiId => 'Their UPI ID';

  @override
  String get splitsNoUpiApp =>
      'No UPI app found. Pay another way, then tap \"Record a payment\".';

  @override
  String get splitsAmountInvalid => 'Enter an amount above zero.';

  @override
  String get splitsSettleFailed => 'Could not record this. Try again.';

  @override
  String get splitsUpiNote => 'Fincy settle up';

  @override
  String get splitsNewTitle => 'Split the bill';

  @override
  String get splitsAmountLabel => 'Amount (₹)';

  @override
  String get splitsNoteLabel => 'What was it for?';

  @override
  String get splitsPickGroup => 'Groups';

  @override
  String get splitsPickPeople => 'People';

  @override
  String get splitsAddPerson => 'Add someone not on Fincy';

  @override
  String get splitsNameLabel => 'Name';

  @override
  String get splitsPhoneLabel => 'Phone number';

  @override
  String get splitsPersonSave => 'Add';

  @override
  String get splitsPersonInvalid => 'Enter a name and a phone number.';

  @override
  String get splitsPhoneLocal => 'Their number stays on this phone.';

  @override
  String get splitsEqually => 'Equally';

  @override
  String get splitsCustom => 'Custom';

  @override
  String get splitsYou => 'You';

  @override
  String get splitsPaidTheBill => 'Paid the bill';

  @override
  String get splitsWillOweYou => 'Will owe you';

  @override
  String get splitsSave => 'Save split';

  @override
  String splitsCustomMismatch(String total) {
    return 'The shares must add up to $total.';
  }

  @override
  String get splitsSaveFailed => 'Could not save the split. Try again.';

  @override
  String get splitsNeedPeople => 'Pick at least one person to split with.';

  @override
  String get splitsNeedAmount => 'Enter the bill amount first.';

  @override
  String splitsShareLabel(String name) {
    return 'Share of $name';
  }

  @override
  String get splitsWaitTitle => 'One moment';

  @override
  String get splitsWaitBody => 'Free plan: 3 splits a day without waiting';

  @override
  String get splitsWaitSeconds => 'seconds to go';

  @override
  String splitsWaitSemantics(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds to go',
      one: '1 second to go',
    );
    return '$_temp0';
  }

  @override
  String get splitsWaitLoading => 'Getting your place in the queue';

  @override
  String get splitsWaitErrorTitle => 'Could not start the countdown';

  @override
  String get splitsGoUnlimited => 'Go unlimited';

  @override
  String get splitsLimitTitle => 'You\'ve used today\'s free splits';

  @override
  String get splitsLimitBody =>
      'Free plan includes 3 splits a day, and 2 more after a short wait. Come back tomorrow, or go unlimited.';

  @override
  String get splitsLimitFree => '3 free';

  @override
  String get splitsLimitWait => '2 after a wait';

  @override
  String get splitsNotNow => 'Not now';

  @override
  String get splitsMoreTitle => 'More';

  @override
  String get splitsMoreLabel => 'More';

  @override
  String get splitsUpiHint =>
      'Enter their UPI ID, like name@bank, to pay in your UPI app.';

  @override
  String splitsPaidConfirmTitle(String amount, String name) {
    return 'Did you pay $amount to $name?';
  }

  @override
  String get splitsPaidYes => 'Yes, I paid';

  @override
  String get splitsPaidNo => 'No, not yet';

  @override
  String get splitsNewGroup => 'New group';

  @override
  String get splitsGroupName => 'Group name';

  @override
  String get splitsGroupNameInvalid => 'Give the group a name.';

  @override
  String get splitsGroupMembers => 'Add people';

  @override
  String get splitsGroupCreate => 'Create group';

  @override
  String get splitsGroupFailed => 'Could not create the group. Try again.';

  @override
  String get splitsGroupOnlyYou =>
      'Only you for now. People who join Fincy later can be added.';

  @override
  String get splitsCategoryTitle => 'Choose a category';

  @override
  String get categoryFood => 'Food';

  @override
  String get categoryGroceries => 'Groceries';

  @override
  String get categoryTransport => 'Transport';

  @override
  String get categoryFuel => 'Fuel';

  @override
  String get categoryShopping => 'Shopping';

  @override
  String get categoryRent => 'Rent';

  @override
  String get categoryUtilities => 'Utilities';

  @override
  String get categorySubscriptions => 'Subscriptions';

  @override
  String get categoryEntertainment => 'Entertainment';

  @override
  String get categoryTravel => 'Travel';

  @override
  String get categoryPersonalTransfer => 'Personal transfer';

  @override
  String get categoryOther => 'Other';

  @override
  String get txnNoCategoryRule =>
      'There is no payee to remember a category for on this payment.';
}
