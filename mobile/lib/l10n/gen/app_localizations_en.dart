// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String linkedMemberWhen(String direction, String date, String time) {
    return '$direction, $date, $time';
  }

  @override
  String get addOpenPad => 'Number pad';

  @override
  String get catSheetOrElse => 'Or something else';

  @override
  String get catSheetSplitInstead => 'Split instead';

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
  String chooserRecentLabel(String payee, String amount) {
    return '$payee, $amount';
  }

  @override
  String get transactionTitle => 'Payment';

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
  String get homeEmptyTitle => 'Nothing spent yet';

  @override
  String get homeEmptyMessage =>
      'Your next payment shows up here by itself. You can also add one.';

  @override
  String get homeEmptyAdd => 'Add a payment';

  @override
  String get homeEmptyIos =>
      'Add a payment by hand, link Gmail or import a bank statement to start.';

  @override
  String get homePermissionTitle => 'Let Fincy read bank messages';

  @override
  String get homePermissionMessage =>
      'They stay on this phone. Without them you add payments by hand.';

  @override
  String get homePermissionAction => 'Turn on';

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
    return '$percent% less than the same days of $month';
  }

  @override
  String heroMore(int percent, String month) {
    return '$percent% more than the same days of $month';
  }

  @override
  String heroSame(String month) {
    return 'Level with the same days of $month';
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
  String get recentTitle => 'Recent';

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
  String get txnSourceShort => 'Bank SMS';

  @override
  String txnBankAccountMethod(String bank, String last4, String method) {
    return '$bank ••$last4 · $method';
  }

  @override
  String txnBankMethod(String bank, String method) {
    return '$bank · $method';
  }

  @override
  String get txnSourceEmail => 'Bank email (Gmail)';

  @override
  String get txnSourceNotification => 'Payment app notification';

  @override
  String get txnSourceSmsEmail => 'Bank SMS and email';

  @override
  String get txnSourceSmsNotification => 'Bank SMS and app notification';

  @override
  String get txnSourceEmailNotification => 'Bank email and app notification';

  @override
  String get txnSourceAll => 'Bank SMS, email and app notification';

  @override
  String payeeFromAccount(String bank, String last4) {
    return 'From your $bank account ••$last4';
  }

  @override
  String payeeFromAccountNoDigits(String bank) {
    return 'From your $bank account';
  }

  @override
  String payeeToAccount(String bank, String last4) {
    return 'To your $bank account ••$last4';
  }

  @override
  String payeeToAccountNoDigits(String bank) {
    return 'To your $bank account';
  }

  @override
  String payeeCardBill(String bank) {
    return '$bank credit card bill';
  }

  @override
  String payeeMethodUpi(String bank) {
    return 'UPI payment · $bank';
  }

  @override
  String payeeMethodCard(String bank) {
    return 'Card payment · $bank';
  }

  @override
  String payeeMethodOther(String bank) {
    return 'Payment · $bank';
  }

  @override
  String get smsViewOriginal => 'View original SMS';

  @override
  String get smsSheetTitle => 'Original SMS';

  @override
  String get smsSender => 'From';

  @override
  String get smsReceived => 'Received';

  @override
  String get smsGone => 'This SMS is no longer on your phone';

  @override
  String get smsNote =>
      'Read from your phone just now. Fincy doesn\'t keep a copy.';

  @override
  String txnPayeeThisMonth(String payee) {
    return 'To $payee this month';
  }

  @override
  String txnPayerThisMonth(String payee) {
    return 'From $payee this month';
  }

  @override
  String txnPayeeInMonth(String payee, String month) {
    return 'To $payee in $month';
  }

  @override
  String txnPayerInMonth(String payee, String month) {
    return 'From $payee in $month';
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
  String get insightsTabOverview => 'Overview';

  @override
  String get insightsTabSpent => 'Spent';

  @override
  String get insightsTabReceived => 'Received';

  @override
  String get insightsOverviewTitle => 'Spending overview';

  @override
  String get insightsMonthOverviewTitle => 'Month overview';

  @override
  String get insightsReceivedTitle => 'Money received';

  @override
  String get insightsCategoriesTitle => 'Nothing to show yet';

  @override
  String get insightsCategoriesMessage =>
      'Where your money went shows here once this month has spending.';

  @override
  String get insightsCategoriesReceivedMessage =>
      'Where your money came from shows here once this month has money received.';

  @override
  String get insightsLoading => 'Adding up this month';

  @override
  String get insightsErrorTitle => 'Could not add up this month';

  @override
  String get insightsErrorMessage =>
      'Something went wrong reading the data on this phone.';

  @override
  String get budgetsEmptyTitle => 'No budgets yet';

  @override
  String get budgetsEmptyMessage =>
      'Set a monthly limit and see what is left as you spend.';

  @override
  String get splitsEmptyTitle => 'No open splits';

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
  String get welcomeTitle => 'Your spending adds itself up.';

  @override
  String get welcomeBody =>
      'Fincy reads your bank messages on this phone. It asks only when unsure, and splits bills with friends. Your messages never leave the phone.';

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
  String get disclosureAlerts =>
      'While payment alerts are on, Fincy reads new bank SMS in the background to notify you, and the messages never leave your phone.';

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
  String get importRescanTitle => 'Reading your past SMS again';

  @override
  String get importRescanBody => 'Fincy learned new bank formats.';

  @override
  String get importTitleDone => 'Reading finished';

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
  String get importFailedTitle => 'Reading stopped';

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
  String get budgetsEmptyAction => 'Set a budget';

  @override
  String get budgetsAdd => 'Add a budget';

  @override
  String get budgetsLoading => 'Reading your budgets';

  @override
  String get budgetsErrorTitle => 'Budgets did not load';

  @override
  String get budgetsErrorMessage => 'Your limits are safe.';

  @override
  String get budgetsErrorRetry => 'Try again';

  @override
  String get budgetsOverallTitle => 'Overall';

  @override
  String get budgetsCategoriesTitle => 'By category';

  @override
  String budgetsOfLimit(String spent, String limit) {
    return '$spent of $limit';
  }

  @override
  String budgetsLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetsOver(String amount) {
    return '$amount over';
  }

  @override
  String budgetsMonthProgress(String month, int day, int days) {
    return '$month · $day of $days days';
  }

  @override
  String budgetsLeftOf(String limit) {
    return 'left of $limit';
  }

  @override
  String budgetsOverLimit(String limit) {
    return 'over your $limit limit';
  }

  @override
  String budgetsPerDay(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'About $amount a day for $_temp0';
  }

  @override
  String get budgetsOverPill => 'Over budget';

  @override
  String get budgetsLockedTitle => 'Category budgets are on Premium';

  @override
  String get budgetsLockedBenefit =>
      'Set a limit for food, travel and more, and watch each one fill up.';

  @override
  String get budgetNewCategoryHint =>
      'Overall is free. Pick a category with Premium.';

  @override
  String get budgetNewTitle => 'New budget';

  @override
  String get budgetEditTitle => 'Edit budget';

  @override
  String get budgetNewAmountLabel => 'Monthly limit in rupees';

  @override
  String get budgetNewAmountInvalid =>
      'Enter an amount above zero, up to 1,00,00,000 rupees.';

  @override
  String get budgetNewCategoryTitle => 'Applies to';

  @override
  String get budgetNewOverall => 'Overall';

  @override
  String get budgetNewLockedHint => 'Premium';

  @override
  String get budgetNewSave => 'Save budget';

  @override
  String get budgetRemove => 'Remove budget';

  @override
  String budgetRemoveTitle(String name) {
    return 'Remove $name budget?';
  }

  @override
  String get budgetRemoveMessage => 'Your payments stay. Only the limit goes.';

  @override
  String get budgetRemoveConfirm => 'Remove';

  @override
  String get budgetRemoved => 'Budget removed';

  @override
  String get budgetRemoveFailed => 'Could not remove the budget. Try again.';

  @override
  String get budgetNewFailed => 'Could not save the budget. Try again.';

  @override
  String get budgetNewBack => 'Back';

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
  String get categoryHealth => 'Health';

  @override
  String get categoryInvestments => 'Investments';

  @override
  String get categoryPhoneInternet => 'Mobile & internet';

  @override
  String get categoryEducation => 'Education';

  @override
  String get categoryPersonalCare => 'Personal care';

  @override
  String get categoryFitness => 'Fitness & sports';

  @override
  String get categoryHomeCare => 'Home & repairs';

  @override
  String get categoryHouseholdHelp => 'Home help & laundry';

  @override
  String get categoryVehicle => 'Vehicle care';

  @override
  String get categoryKids => 'Kids';

  @override
  String get categoryPets => 'Pets';

  @override
  String get categoryGifts => 'Gifts';

  @override
  String get categoryDonations => 'Donations';

  @override
  String get categoryInsurance => 'Insurance';

  @override
  String get categoryLoanEmi => 'Loan & EMI';

  @override
  String get categoryTaxesFees => 'Taxes & fees';

  @override
  String get categoryCash => 'Cash withdrawal';

  @override
  String get categoryOther => 'Other';

  @override
  String get categorySalary => 'Salary';

  @override
  String get categoryRefund => 'Refund';

  @override
  String get categoryInterest => 'Interest';

  @override
  String get categoryCashback => 'Cashback';

  @override
  String get categoryInvestmentReturns => 'Investment returns';

  @override
  String get categoryFromPeople => 'From friends & family';

  @override
  String get categoryOtherIncome => 'Other income';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileLoading => 'Loading your profile';

  @override
  String get profileLoadErrorTitle => 'Could not load';

  @override
  String get profileLoadErrorMessage => 'Check your connection and try again.';

  @override
  String get profileRetry => 'Try again';

  @override
  String get profileActionFailed => 'That did not work. Try again.';

  @override
  String get profileReauthPhone =>
      'Confirm your phone number to delete the account.';

  @override
  String get profileEditAction => 'Edit profile';

  @override
  String get profileOrbLabel => 'Your orb';

  @override
  String get profilePersonalityStarting => 'Getting started';

  @override
  String get profilePersonalitySaver => 'Steady saver';

  @override
  String get profilePersonalityBalanced => 'Balanced';

  @override
  String get profilePersonalityTight => 'Tight month';

  @override
  String get profilePersonalityOver => 'Overspending';

  @override
  String get planPremium => 'Premium';

  @override
  String get planFree => 'Free';

  @override
  String get profileStatSavings => 'Savings rate, last month';

  @override
  String get profileStatPayments => 'Payments tracked';

  @override
  String get profileStatMonths => 'Months tracked';

  @override
  String get profileGroupYou => 'You';

  @override
  String get profileGroupMoney => 'Your money';

  @override
  String get profileGroupApp => 'The app';

  @override
  String get yearTitle => 'Your year';

  @override
  String get milestonesTitle => 'Milestones';

  @override
  String get inviteTitle => 'Invite friends';

  @override
  String get banksTitle => 'Bank accounts';

  @override
  String get upiTitle => 'My UPI IDs';

  @override
  String get profileRecurring => 'Recurring payments';

  @override
  String get rulesTitle => 'Categories and rules';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageTitle => 'Language';

  @override
  String get helpTitle => 'Help and what is new';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get editProfileOrbColour => 'Orb colour';

  @override
  String get editProfileName => 'Name';

  @override
  String get editProfileNameError => 'Enter your name';

  @override
  String get editProfileEmail => 'Email (optional)';

  @override
  String get editProfileEmailError => 'Enter a valid email';

  @override
  String get editProfileSave => 'Save';

  @override
  String get editProfileSaving => 'Saving…';

  @override
  String profileRingOf(int total) {
    return 'of $total';
  }

  @override
  String profileRulesRing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'rules',
      one: 'rule',
    );
    return '$_temp0';
  }

  @override
  String get banksEmptyTitle => 'No accounts yet';

  @override
  String get banksEmptyMessage =>
      'Accounts show up here as Fincy reads your bank messages.';

  @override
  String get upiEmptyTitle => 'No UPI IDs yet';

  @override
  String get upiEmptyMessage =>
      'Fincy cannot tell your own UPI IDs from payees yet, so none are listed.';

  @override
  String get languageNote =>
      'The app is in English for now. More Indian languages are coming.';

  @override
  String get inviteBody =>
      'Friends who join with your code get 30 days of Premium, and so do you.';

  @override
  String get inviteYourCode => 'Your code';

  @override
  String get inviteCopy => 'Copy code';

  @override
  String get inviteCopied => 'Code copied';

  @override
  String get helpWhatsNew => 'What is new';

  @override
  String get helpQuestions => 'Questions';

  @override
  String get helpNew1Title => 'New look';

  @override
  String get helpNew1Body =>
      'Big type and silk colour cards, in Paper and Ink.';

  @override
  String get helpNew2Title => 'Split limit';

  @override
  String get helpNew2Body => '3 free splits a day, then a short wait.';

  @override
  String get helpNew3Title => 'Trends';

  @override
  String get helpNew3Body => 'A year of spending, month by month.';

  @override
  String get helpFaq1Q => 'Why does Fincy need SMS access?';

  @override
  String get helpFaq1A =>
      'Bank alerts are where most payments are written down. Fincy reads transaction messages on your phone and ignores everything else.';

  @override
  String get helpFaq1QIos => 'How does Fincy see my payments?';

  @override
  String get helpFaq1AIos =>
      'From bank emails if you link Gmail, bank statements you import and payments you add by hand.';

  @override
  String get helpFaq2Q => 'Is my data uploaded?';

  @override
  String get helpFaq2A =>
      'Your payments and categories stay on this phone. Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.';

  @override
  String get helpFaq3Q => 'How are splits counted?';

  @override
  String get helpFaq3A =>
      'Each expense you split counts once, however many people share it. Free includes 3 a day, and 2 more after a short wait; Premium has no limit.';

  @override
  String get helpFaq4Q => 'How do I cancel Premium?';

  @override
  String get helpFaq4A =>
      'Open Settings, then Plan, and choose Manage. You keep Premium until the end of the period you paid for.';

  @override
  String get rulesIntro =>
      'What Fincy learned from your corrections. Remove a rule and Fincy asks about it again.';

  @override
  String get rulesEmpty =>
      'No rules yet. Fincy learns one each time you correct a category.';

  @override
  String get rulesAddTitle => 'Add a rule';

  @override
  String get rulesPatternLabel => 'Payee name or UPI ID';

  @override
  String get rulesAdd => 'Save rule';

  @override
  String get yearEmptyTitle => 'Set a budget first';

  @override
  String get yearEmptyMessage =>
      'Your year shows the days you stayed under your overall monthly budget.';

  @override
  String get yearEmptyAction => 'Open Budgets';

  @override
  String get yearLegend => 'Teal dots are days under budget.';

  @override
  String get milestoneTracked30 => '30 days tracked';

  @override
  String get milestoneTracked90 => '90 days tracked';

  @override
  String get milestonePayments100 => '100 payments tracked';

  @override
  String get milestonePayments500 => '500 payments tracked';

  @override
  String get milestoneFirstRule => 'Teach Fincy a rule';

  @override
  String get milestoneInvite => 'Invite a friend';

  @override
  String get milestonesGroupDone => 'Done';

  @override
  String get milestonesGroupProgress => 'In progress';

  @override
  String get milestonesGroupTodo => 'Not yet';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsTabOrder => 'Tab order';

  @override
  String get tabOrderHint =>
      'Move a tab with the arrows. The first tab is where the app opens.';

  @override
  String get tabOrderReset => 'Reset to default';

  @override
  String get themeSystem => 'System';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeAuto => 'Auto';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsAppLock => 'App lock';

  @override
  String get settingsYourData => 'Your data';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsPrivacy => 'Data and privacy';

  @override
  String get settingsCategories => 'Categories';

  @override
  String get settingsImport => 'Re-read messages';

  @override
  String get settingsExport => 'Export data';

  @override
  String get settingsPlan => 'Plan';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsDelete => 'Delete account';

  @override
  String get amountHiddenLabel => 'Amount hidden';

  @override
  String get settingsHideAmounts => 'Hide amounts on Home';

  @override
  String get settingsHideAmountsSub => 'Shows ₹ •••• until you tap the total';

  @override
  String get settingsAbout => 'About';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutLicences => 'Open-source licences';

  @override
  String get aboutPrivacyPolicy => 'Privacy policy';

  @override
  String get aboutTerms => 'Terms';

  @override
  String get aboutLinkFailed => 'Could not open the link.';

  @override
  String get planManage => 'Manage subscription';

  @override
  String get planManageFailed => 'Could not open the store page.';

  @override
  String get planRestore => 'Restore purchases';

  @override
  String get planRestoring => 'Restoring…';

  @override
  String get planRestoreSuccess => 'Premium restored.';

  @override
  String get planRestoreNone => 'No purchases found for this store account.';

  @override
  String get planRestoreError => 'Could not restore. Try again.';

  @override
  String get planRestoreOwned =>
      'That purchase belongs to another Fincy account.';

  @override
  String get notifyIntro =>
      'Choose what Fincy puts in your inbox and whether it sends split updates. Alerts on your lock screen follow your phone settings.';

  @override
  String get notifyPayments => 'Payments';

  @override
  String get notifyPaymentsSub => 'Money in and out, as Fincy reads it';

  @override
  String get importSectionIntro =>
      'Fincy re-reads all your messages: SMS on this phone, your linked email and payment notifications. It adds the payments it finds.';

  @override
  String get refreshHardStarted => 'Re-reading all messages';

  @override
  String get refreshHardTooSoon => 'Up to date · checked for new messages';

  @override
  String get importSectionIos =>
      'An iPhone has no SMS inbox to read. Add payments by hand, link Gmail or import a bank statement.';

  @override
  String get importSectionIdle => 'Tap Read again to check all your messages.';

  @override
  String get importSectionRunning => 'Importing…';

  @override
  String get importAgain => 'Read again';

  @override
  String get exportIntro =>
      'Save your ledger as a CSV file for a spreadsheet. Amounts are in rupees and dates are in IST.';

  @override
  String get exportAction => 'Export as CSV';

  @override
  String get exportBusy => 'Preparing…';

  @override
  String get exportFailed => 'Could not export. Try again.';

  @override
  String exportCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString transactions',
      one: '1 transaction',
      zero: 'No transactions to export',
    );
    return '$_temp0';
  }

  @override
  String get privacyBody =>
      'Your payments and categories stay on this phone. Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.';

  @override
  String get planPremiumBody => 'You have Premium.';

  @override
  String get planFreeBody => 'You are on the Free plan.';

  @override
  String get planUpgrade => 'Upgrade to Premium';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutMessage =>
      'This removes your Fincy data from this phone: your payments, budgets, rules and settings. Your account and your splits stay on our servers. Signing in again and letting Fincy read your messages brings back only the payments Fincy finds in your messages. Payments you added by hand or imported from a bank statement do not come back.';

  @override
  String get signOutMessageIos =>
      'This removes your Fincy data from this phone: your payments, budgets, rules and settings. Your account and your splits stay on our servers. Signing in again does not bring back your payments, including ones you added by hand or imported from a bank statement.';

  @override
  String get signOutConfirm => 'Sign out';

  @override
  String get signOutAll => 'Sign out of all devices';

  @override
  String get deleteTitle => 'Delete your account?';

  @override
  String get deleteMessage =>
      'This deletes your account and everything stored on our servers, then clears the payments on this phone. It cannot be undone. You will be asked to sign in again to confirm.';

  @override
  String get deleteConfirm => 'Verify and delete';

  @override
  String banksPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '$count payment',
    );
    return '$_temp0';
  }

  @override
  String languageSelected(String language) {
    return '$language, selected';
  }

  @override
  String inviteCodeLabel(String code) {
    return 'Your code, $code';
  }

  @override
  String inviteJoined(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count friends joined',
      one: '$count friend joined',
      zero: 'No one has joined yet',
    );
    return '$_temp0';
  }

  @override
  String inviteMonthsEarned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free months earned',
      one: '$count free month earned',
    );
    return '$_temp0';
  }

  @override
  String rulesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rules',
      one: '$count rule',
    );
    return '$_temp0';
  }

  @override
  String rulesRemove(String pattern) {
    return 'Remove rule for $pattern';
  }

  @override
  String yearUnder(int under, int tracked) {
    return '$under of $tracked days under budget';
  }

  @override
  String get yearBestMonthLabel => 'Best month';

  @override
  String yearBestMonthValue(String month, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$month · $_temp0';
  }

  @override
  String get yearLongestStreakLabel => 'Longest streak';

  @override
  String yearStreakValue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String milestoneProgress(int value, int target) {
    return '$value of $target';
  }

  @override
  String milestonesDone(int done, int total) {
    return '$done of $total done';
  }

  @override
  String milestonesLeft(int progress, int todo) {
    return '$progress in progress, $todo to go';
  }

  @override
  String get deleteDataRemainsTitle => 'Account deleted';

  @override
  String get deleteDataRemainsMessage =>
      'Your account is deleted. We couldn\'t clear this phone\'s data. Open Settings, then Apps, then Fincy, then Clear storage, or reinstall the app.';

  @override
  String get deleteDataRemainsMessageIos =>
      'Your account is deleted. We couldn\'t clear this phone\'s data. Delete Fincy from your iPhone and install it again.';

  @override
  String get deleteDataRemainsContinue => 'Continue';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeSearchLabel => 'Search transactions';

  @override
  String get homeBellLabel => 'Inbox';

  @override
  String homeBellUnread(int count) {
    return 'Inbox, $count unread';
  }

  @override
  String get homeAvatarLabel => 'Profile';

  @override
  String get transactionsTitle => 'All transactions';

  @override
  String get transactionsSearchHint => 'Payee, category or amount';

  @override
  String get transactionsSearchLabel => 'Search';

  @override
  String get transactionsDirectionAll => 'All';

  @override
  String get transactionsDirectionSpent => 'Spent';

  @override
  String get transactionsDirectionReceived => 'Received';

  @override
  String get transactionsDateAny => 'Any date';

  @override
  String get transactionsDateWeek => 'Last 7 days';

  @override
  String get transactionsDateThisMonth => 'This month';

  @override
  String get transactionsDateLastMonth => 'Last month';

  @override
  String get transactionsCategoryAll => 'All categories';

  @override
  String transactionsSubcategoryAll(String category) {
    return 'All $category';
  }

  @override
  String get transactionsEmptyTitle => 'No transactions yet';

  @override
  String get transactionsEmptyMessage =>
      'Payments Fincy finds will be listed here.';

  @override
  String get transactionsNoMatchTitle => 'No matches';

  @override
  String get transactionsNoMatchMessage =>
      'Try another search or clear the filters.';

  @override
  String get transactionsClearFilters => 'Clear filters';

  @override
  String transactionsRangeChip(String from, String to) {
    return '$from to $to';
  }

  @override
  String transactionsClearChip(String filter) {
    return 'Clear filter $filter';
  }

  @override
  String habitShowPayments(String name) {
    return 'Show payments for $name';
  }

  @override
  String get chartOpensPayments => 'Opens these payments';

  @override
  String get chartOpensCalendar => 'Opens the calendar';

  @override
  String get transactionsLockedTitle => 'Older transactions';

  @override
  String get transactionsLockedBenefit =>
      'Free shows the last 3 months. Premium keeps your full history.';

  @override
  String inboxNewCount(int count) {
    return '$count new';
  }

  @override
  String inboxTotalCount(int count) {
    return '$count total';
  }

  @override
  String get transactionsMonthSpent => 'Spent this month';

  @override
  String get transactionsMonthReceived => 'Received this month';

  @override
  String transactionsSummaryRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get transactionsSummaryReview => 'Payments to review';

  @override
  String get transactionsSummaryUnsure => 'Unsure payments';

  @override
  String transactionsSummarySlice(String kind, String range) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'received': 'Received $range',
      'other': 'Spent $range',
    });
    return '$_temp0';
  }

  @override
  String get transactionsPeriodThisMonth => 'this month';

  @override
  String get transactionsPeriodLastMonth => 'last month';

  @override
  String get transactionsPeriodWeek => 'in the last 7 days';

  @override
  String get transactionsPeriodAll => '· all time';

  @override
  String get transactionsPeriodFree => '· last 3 months';

  @override
  String transactionsSummaryAt(String name, String range) {
    return 'Spent at $name $range';
  }

  @override
  String transactionsMonthIn(String amount) {
    return '$amount in';
  }

  @override
  String transactionsMonthPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get transactionsToday => 'Today';

  @override
  String transactionsMonthLabel(String month, int day, int days) {
    return '$month, day $day of $days';
  }

  @override
  String get inboxTitle => 'Inbox';

  @override
  String get inboxEmptyTitle => 'All caught up';

  @override
  String get inboxEmptyMessage => 'Payments and new patterns show up here.';

  @override
  String get inboxMarkAllRead => 'Mark all read';

  @override
  String get inboxClear => 'Clear all';

  @override
  String get inboxUnread => 'Unread';

  @override
  String inboxPaymentSpent(String amount, String payee) {
    return 'Spent $amount at $payee';
  }

  @override
  String inboxPaymentReceived(String amount, String payee) {
    return 'Received $amount from $payee';
  }

  @override
  String inboxPaymentMoved(String amount, String payee) {
    return 'Moved $amount · $payee';
  }

  @override
  String inboxPaymentCardBill(String amount, String payee) {
    return 'Paid $amount · $payee';
  }

  @override
  String inboxPaymentLinked(String amount, String payee) {
    return 'Linked · $amount · $payee';
  }

  @override
  String inboxPaymentNot(String amount, String payee) {
    return 'Not a payment: $amount · $payee';
  }

  @override
  String inboxPaymentCheck(String amount, String payee) {
    return 'Check this: $amount · $payee';
  }

  @override
  String get signInTagline2 => 'Split it without the maths.';

  @override
  String get signInTruecaller => 'One-tap login';

  @override
  String get signInPhoneHint => 'Mobile number';

  @override
  String get signInPhoneLabel => 'Mobile number, 10 digits';

  @override
  String get signInGetOtp => 'Get OTP';

  @override
  String get signInGoogle => 'Continue with Google';

  @override
  String get signInApple => 'Continue with Apple';

  @override
  String signInTerms(String terms, String privacy) {
    return 'By continuing you agree to the $terms and $privacy.';
  }

  @override
  String get signInTermsLink => 'Terms';

  @override
  String get signInPrivacyLink => 'Privacy policy';

  @override
  String get signInBusy => 'Signing in';

  @override
  String get signInErrorInvalidPhone => 'Enter a 10-digit mobile number.';

  @override
  String get signInErrorNetwork =>
      'No connection. Check your internet and try again.';

  @override
  String get signInErrorUnavailable =>
      'This sign-in method is not available on this phone. Use another one.';

  @override
  String get signInErrorFailed => 'Sign-in did not work. Try again.';

  @override
  String get signInErrorTooMany =>
      'Too many attempts. Wait a few minutes and try again.';

  @override
  String get signInErrorInvalidCode =>
      'That code is not right. Check it and try again.';

  @override
  String get otpTitle => 'Enter the code';

  @override
  String otpSentTo(String phone) {
    return 'Sent to $phone';
  }

  @override
  String get otpAutoRead =>
      'Fincy is reading the code from your SMS. You can also type it.';

  @override
  String otpResendIn(String time) {
    return 'Resend code in $time';
  }

  @override
  String get otpResend => 'Resend code';

  @override
  String get otpChangeNumber => 'Change number';

  @override
  String get otpVerify => 'Verify';

  @override
  String get otpFieldLabel => '6-digit code';

  @override
  String get nameTitle => 'What should we call you?';

  @override
  String get nameBody => 'This is how friends see you in splits.';

  @override
  String get nameField => 'Your name';

  @override
  String get nameContinue => 'Continue';

  @override
  String get nameSkip => 'Skip for now';

  @override
  String get nameSaveFailed =>
      'Could not save your name. Try again, or skip for now.';

  @override
  String get swipesNext => 'Next';

  @override
  String get shortcutsTitle => 'Set up Shortcuts';

  @override
  String get shortcutsBody =>
      'iPhone has no SMS access, so a Shortcut hands each bank message to Fincy. Three steps.';

  @override
  String get shortcutsStep1 => 'Add the shortcut';

  @override
  String get shortcutsStep1Body => 'Tap Add to Shortcuts, then Add Shortcut.';

  @override
  String get shortcutsStep2 => 'Turn it on';

  @override
  String get shortcutsStep2Body =>
      'Tap Open Automation and switch the automation on.';

  @override
  String get shortcutsStep3 => 'Allow it once';

  @override
  String get shortcutsStep3Body => 'Tap Allow the first time it runs.';

  @override
  String get shortcutsDone => 'I have set it up';

  @override
  String get shortcutsLater => 'Set up later';

  @override
  String get notifTitle => 'Stay in the loop';

  @override
  String get notifBody =>
      'Fincy can nudge you at the right moment. You choose which, any time in Settings.';

  @override
  String get notifSplit => 'Split updates';

  @override
  String get notifPayments => 'Payment alerts';

  @override
  String get notifPaymentsBody =>
      'Hear about new payments, with Split and Change category.';

  @override
  String get notifSplitBody =>
      'Invites, new splits and settlements from your people.';

  @override
  String get notifAllow => 'Allow notifications';

  @override
  String get notifNotNow => 'Not now';

  @override
  String get importFlowDone => 'Finish';

  @override
  String get lockBody => 'Use your phone\'s screen lock to continue.';

  @override
  String get lockWelcome => 'Welcome back';

  @override
  String get lockButton => 'Unlock';

  @override
  String get lockFailed => 'Could not unlock. Try again.';

  @override
  String get lockReason => 'Unlock Fincy';

  @override
  String get signInErrorConflict =>
      'This sign-in is already linked to another Fincy account. Use the method you first signed up with.';

  @override
  String get signInErrorProvider =>
      'This sign-in method is not working right now. Try again later or use another method.';

  @override
  String get lockUnavailable =>
      'This phone has no screen lock or biometric set up. Set one in your phone settings, then try again.';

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
  String get paywallFeatureBudgets => 'Per-category budgets';

  @override
  String get paywallFeatureRecurring => 'Recurring and subscription detection';

  @override
  String get paywallFeatureSplits => 'Unlimited splits';

  @override
  String get paywallStartTrial => 'Start 7-day free trial';

  @override
  String get paywallRestore => 'Restore purchases';

  @override
  String get paywallFootnote => 'Cancel anytime in your store account.';

  @override
  String get paywallTerms => 'Terms';

  @override
  String get termsTitle => 'Terms';

  @override
  String get termsPlaceholder =>
      'Placeholder text. The final terms replace this page before release.';

  @override
  String get termsBody =>
      'Fincy keeps your payments and categories on this phone. Splits with people on Fincy are kept on our server. Premium is billed by your store account and renews until you cancel it there. You can restore a purchase on any phone signed in to the same store account.';

  @override
  String get paywallFallbackNote =>
      'Standard prices. Your store shows the final price before you pay. Cancel anytime in your store account.';

  @override
  String get paywallPending => 'Waiting for the store.';

  @override
  String get paywallVerifying => 'Confirming your purchase.';

  @override
  String get paywallSuccess => 'Premium is on.';

  @override
  String get paywallCancelled => 'Purchase cancelled. You were not charged.';

  @override
  String get stateReadingTitle => 'Reading your messages';

  @override
  String get refreshPullMore => 'Pull more to re-read everything';

  @override
  String get refreshReleaseHard => 'Release to re-read everything';

  @override
  String get readGlowUpdating => 'Updating';

  @override
  String get stateReadingMessage =>
      'Totals appear when Fincy has read them all.';

  @override
  String get stateLoadingTitle => 'One moment';

  @override
  String get stateOfflineTitle => 'No internet';

  @override
  String get stateOfflineMessage => 'Connect to the internet and try again.';

  @override
  String get stateUnreachableTitle => 'Can\'t reach Fincy';

  @override
  String get stateUnreachableMessage =>
      'Fincy\'s servers aren\'t answering. Try again in a little while.';

  @override
  String get stateRetry => 'Try again';

  @override
  String get paywallOffline =>
      'No internet. Connect to the internet and try again.';

  @override
  String get paywallUnconfirmed =>
      'Fincy can\'t confirm your Premium right now. Connect to the internet to check.';

  @override
  String get paywallError =>
      'The purchase did not go through. Try again, or restore purchases.';

  @override
  String get paywallOwned => 'This purchase belongs to another Fincy account.';

  @override
  String get paywallDone => 'Done';

  @override
  String get insightsSeePayments => 'See payments';

  @override
  String get insightsViewAll => 'View all';

  @override
  String get trendsTitle => 'Trends';

  @override
  String get trendsLockedTitle => 'Trends are on Premium';

  @override
  String get premiumFreeShows => 'Free shows';

  @override
  String get premiumPremiumShows => 'Premium shows';

  @override
  String get trendsCompareFree => '3 months';

  @override
  String get trendsComparePremium => '12 months';

  @override
  String get trendsLockedBenefit =>
      'See a year of spending and your cash flow month by month.';

  @override
  String get yearLockedTitle => 'Your year is on Premium';

  @override
  String get yearLockedBenefit =>
      'See each day of the last 7 months, under or over budget.';

  @override
  String get exportLockedTitle => 'Export is on Premium';

  @override
  String get exportLockedBenefit =>
      'Save your whole ledger as a CSV file for a spreadsheet.';

  @override
  String get trendsSpentInYear => 'Last 12 months';

  @override
  String get trendsEachMonth => 'Spent each month';

  @override
  String trendsBarsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Spent each month for the last $count months',
      one: 'Spent this month',
    );
    return '$_temp0';
  }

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
  String get trendsOverspent => 'Overspent';

  @override
  String get trendsLoading => 'Loading your trends';

  @override
  String get trendsErrorTitle => 'Could not load trends';

  @override
  String get trendsErrorMessage =>
      'Your payments are safe. Try again in a moment.';

  @override
  String get trendsEmptyTitle => 'No spending to chart yet';

  @override
  String get trendsEmptyMessage =>
      'Your months fill in here as Fincy finds your payments.';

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
      other: '$count recurring payments found',
      one: '1 recurring payment found',
    );
    return '$_temp0';
  }

  @override
  String recurringNext(String date) {
    return 'Next $date';
  }

  @override
  String recurringExpected(String date) {
    return 'Expected $date';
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

  @override
  String get splitsAdd => 'New split';

  @override
  String get splitsLoading => 'Loading your splits';

  @override
  String get splitsDeviceOnlyNote =>
      'The list below has only people not on Fincy yet.';

  @override
  String get splitsDeviceOnlyPeople =>
      'Splits can\'t be saved until Fincy\'s server answers.';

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
  String get splitsOwedToYou => 'Owed to you';

  @override
  String get splitsLentThisMonth => 'Lent this month';

  @override
  String homeOwedToYou(String amount) {
    return 'Owed to you $amount';
  }

  @override
  String get splitsYouOwe => 'You owe';

  @override
  String get splitsGroupsEmpty =>
      'Make a group for trips, flats or anything you share.';

  @override
  String get splitsGroups => 'Groups';

  @override
  String get splitsNetWithYou => 'Net with you';

  @override
  String splitsYouGetBack(String amount) {
    return 'You get back $amount';
  }

  @override
  String splitsGroupYouOwe(String amount) {
    return 'You owe $amount';
  }

  @override
  String get splitsGroupSettled => 'Settled';

  @override
  String get splitsOverview => 'Overview';

  @override
  String get splitsOverviewEmpty =>
      'No one owes anything yet. Split a bill and it shows here.';

  @override
  String get splitsOnlyOnPhone => 'Only on your phone';

  @override
  String get splitsJustYouTwo => 'Just you two';

  @override
  String get splitsDeletedGroup => 'Deleted group';

  @override
  String splitsPartLine(String label, String amount) {
    return '$label · $amount';
  }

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
  String get splitsOwesYou => 'Owes you';

  @override
  String get splitsRowLent => 'You lent';

  @override
  String get splitsRowBorrowed => 'You borrowed';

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
  String splitsYouPaid(String date) {
    return 'You paid · $date';
  }

  @override
  String splitsPaidBy(String name, String date) {
    return '$name paid · $date';
  }

  @override
  String splitsPaidAddedBy(String paid, String name) {
    return '$paid · Added by $name';
  }

  @override
  String splitsPaidAddedByYou(String paid) {
    return '$paid · Added by you';
  }

  @override
  String get splitsExpenseFallback => 'Shared expense';

  @override
  String get splitsNoExpenses => 'No expenses in this group yet.';

  @override
  String get splitsGroupSplit => 'Add a split';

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
  String get splitsHistoryFailed => 'Could not load the history.';

  @override
  String splitsPendingPhone(String phone) {
    return 'Not on Fincy yet · $phone';
  }

  @override
  String splitsSettledWith(String name) {
    return 'You are settled up with $name.';
  }

  @override
  String splitsSettledInGroup(String name) {
    return 'You are settled up with $name in this group.';
  }

  @override
  String splitsCancelOut(String name) {
    return 'Balances with $name cancel out.';
  }

  @override
  String get splitsBalancesCancelOut => 'Balances cancel out';

  @override
  String get splitsNoMoney => 'No money moves';

  @override
  String get splitsAmount => 'Amount';

  @override
  String get splitsRecordReceived => 'Record a payment I received';

  @override
  String get splitsMarkSettled => 'Mark as settled';

  @override
  String get splitsRecordPaid => 'Record a payment I made';

  @override
  String get splitsAmountInvalid => 'Enter an amount above zero.';

  @override
  String get splitsSettleFailed => 'Could not record this. Try again.';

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
  String get splitsAddPerson => 'Add person';

  @override
  String get splitsNameLabel => 'Name';

  @override
  String get splitsPhoneLabel => 'Phone number';

  @override
  String get splitsPersonSave => 'Add';

  @override
  String get splitsPersonInvalid => 'Enter a name and a phone number.';

  @override
  String get addPersonBadNumber => 'Enter a valid Indian mobile number.';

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
  String splitsOwesPerson(String name) {
    return 'Owes $name';
  }

  @override
  String splitsWaitNth(int n) {
    return '${n}th split today';
  }

  @override
  String get splitsWaitThenSave => 'Then save your split';

  @override
  String get splitsWaitThenPick => 'Then you choose the payment';

  @override
  String get splitsWaitThenForm => 'Then you fill in the split';

  @override
  String get splitsWaitChoose => 'Choose a payment';

  @override
  String get splitsWaitContinue => 'Continue';

  @override
  String get splitsSkipWait => 'Skip the wait with Premium';

  @override
  String get splitsSeePremium => 'See Premium';

  @override
  String get splitsUnitHours => 'h';

  @override
  String get splitsUnitMinutes => 'min';

  @override
  String get splitsUnitSeconds => 's';

  @override
  String splitsLimitLeft(int hours, int minutes) {
    return '$hours hours and $minutes minutes left';
  }

  @override
  String splitsUseBoxes(int used, int total) {
    return '$used of $total splits used today';
  }

  @override
  String get splitsSave => 'Save split';

  @override
  String get splitsAlreadySaved =>
      'Your earlier try was saved. These changes were not.';

  @override
  String get splitsLeftMemberOwes =>
      'Nothing was changed: someone who left the group would owe money. Add them back to the group first.';

  @override
  String get splitsDeletedGroupOwes =>
      'Nothing was changed: the group is deleted, and someone in it would owe money.';

  @override
  String get splitsSaveFailed => 'Could not save the split. Try again.';

  @override
  String get splitsNeedPeople => 'Pick at least one person to split with.';

  @override
  String get splitsNeedOtherShare => 'Give someone else a share of this split.';

  @override
  String get splitsNeedAmount => 'Enter the bill amount first.';

  @override
  String splitsShareLabel(String name) {
    return 'Share of $name';
  }

  @override
  String get splitsWaitTitle => 'One moment';

  @override
  String get splitsWaitBody =>
      'Your first 3 went straight through. The 4th and 5th each wait 10 seconds.';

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
  String get splitsWaitLoading => 'Starting the countdown';

  @override
  String get splitsWaitErrorTitle => 'Could not start the countdown';

  @override
  String get splitsLimitTitle => 'You\'ve used all 5 splits today';

  @override
  String get splitsLimitBody => 'New splits at 12 am, in';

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
  String get splitsGroupInviteFailed =>
      'The group was created, but not everyone was added. Try again.';

  @override
  String get splitsCategoryTitle => 'Choose a category';

  @override
  String get reverifyTitle => 'Confirm it is you';

  @override
  String get reverifyBody =>
      'Type the mobile number on your Fincy account. We send it a code to confirm it is you.';

  @override
  String reverifyHint(String phone) {
    return 'The number on your account is $phone.';
  }

  @override
  String get reverifySend => 'Send code';

  @override
  String get signInErrorOwnerUnreadable =>
      'Couldn\'t check this phone\'s data. Try again.';

  @override
  String get signInDataCleared =>
      'A different account signed in, so the last account\'s data on this phone was cleared.';

  @override
  String get signInReferralToggle => 'Have an invite code?';

  @override
  String get signInReferralField => 'Invite code';

  @override
  String get signInErrorReferral =>
      'That invite code does not look right. Check it, or clear the field.';

  @override
  String get paywallSubscribe => 'Subscribe';

  @override
  String get deleteSubscriptionAndroid =>
      'You have a Premium subscription. Deleting your account cancels its renewal on Google Play.';

  @override
  String get deleteSubscriptionIos =>
      'You have a Premium subscription, and deleting your account does not cancel it. Cancel it in your App Store subscriptions first, or Apple keeps charging you.';

  @override
  String get deleteManageSubscription => 'Manage subscription';

  @override
  String get splitsNotConnected =>
      'You can only split with people in a group with you or who accepted your request. Create a group to invite them.';

  @override
  String get splitsNotConnectedAction => 'Create a group';

  @override
  String importMessagesRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'messages read',
      one: 'message read',
    );
    return '$_temp0';
  }

  @override
  String importPaymentsFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'payments found',
      one: 'payment found',
    );
    return '$_temp0';
  }

  @override
  String get importAlreadySaved => 'already saved';

  @override
  String get importRetrying => 'Trying again';

  @override
  String get importStillFailed => 'Still couldn\'t read your messages';

  @override
  String importStillFailedAt(String message, String time) {
    return '$message · $time';
  }

  @override
  String get importStillWorks => 'Still works without SMS';

  @override
  String get importWorksAdd => 'Add payments yourself';

  @override
  String get importWorksAddBody => 'Cash and card, in a few taps.';

  @override
  String get importWorksSplit => 'Split with friends';

  @override
  String get importWorksSplitBody => 'Groups and balances as usual.';

  @override
  String get importWorksBudgets => 'Budgets';

  @override
  String get importWorksBudgetsBody => 'Set limits and track them.';

  @override
  String profileMoodUnder(String amount) {
    return 'Calm month. You\'re $amount under budget.';
  }

  @override
  String get profileMoodSpent => 'You\'ve used your whole budget this month.';

  @override
  String profileMoodOver(String amount) {
    return 'You\'re $amount over budget this month.';
  }

  @override
  String get profileMoodStarting =>
      'Fincy reads your money mood after a full month with money in and at least 5 payments.';

  @override
  String get profileMoodSaver =>
      'You kept a good share of what came in last month.';

  @override
  String get profileMoodBalanced =>
      'Money in and money out were close last month.';

  @override
  String get profileMoodTight =>
      'Last month was tight: most of what came in went out.';

  @override
  String get profileMoodOver2 => 'You spent more than came in last month.';

  @override
  String get profileYearHead => 'Month by month';

  @override
  String get profileYearHint => 'Spend vs budget';

  @override
  String profileYearStripLabel(String spent, String budget) {
    return 'Your spending month by month against your budget. $spent this month of $budget.';
  }

  @override
  String profileYearSpent(String amount) {
    return '$amount this month';
  }

  @override
  String profileYearBudget(String amount) {
    return 'Budget $amount';
  }

  @override
  String get profileMilestonesHead => 'Milestones';

  @override
  String profileMilestonesCount(int done, int total) {
    return '$done of $total';
  }

  @override
  String get rulesHead => 'What Fincy learned';

  @override
  String rulesFromYou(int count) {
    return '$count from you';
  }

  @override
  String rulesSharedCount(int count) {
    return '$count shared';
  }

  @override
  String get rulesLearnedYou => 'Learned from you';

  @override
  String get rulesLearnedShared => 'Shared by other Fincy users';

  @override
  String rulesEditTooltip(String pattern) {
    return 'Change category for $pattern';
  }

  @override
  String get rulesRemoveLabel => 'Remove';

  @override
  String rulesEditTitle(String pattern) {
    return 'Move $pattern to';
  }

  @override
  String get inviteShare => 'Share invite';

  @override
  String inviteShareText(String code) {
    return 'Join me on Fincy and we both get 30 days of Premium. Use my code $code.';
  }

  @override
  String get upiSelfNote =>
      'Payments between your own IDs are self-transfers, not spending.';

  @override
  String get languagePreview => 'Preview';

  @override
  String get inviteOneMonth => '1 month';

  @override
  String get notificationsBody =>
      'Fincy reads payment notifications only when you allow it in your phone settings.';

  @override
  String get exportSectionBody => 'Data export is coming in a later update.';

  @override
  String insightsSliceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String insightsPayerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payers',
      one: '1 payer',
    );
    return '$_temp0';
  }

  @override
  String insightsSliceLabel(String name, int percent, String amount) {
    return '$name, $percent percent, $amount';
  }

  @override
  String get addTitle => 'Add expense';

  @override
  String get addTitleReceived => 'Add money received';

  @override
  String get addSpent => 'Spent';

  @override
  String get addReceived => 'Received';

  @override
  String get addDate => 'Date';

  @override
  String get addToday => 'Today';

  @override
  String addSavedReceived(String amount) {
    return 'Added $amount received';
  }

  @override
  String get addAmountLabel => 'Amount in rupees';

  @override
  String addAmountValue(String amount) {
    return '$amount rupees';
  }

  @override
  String get addCategoryLabel => 'Category';

  @override
  String get addBackspace => 'Delete last digit';

  @override
  String get addSave => 'Save';

  @override
  String get addSaving => 'Saving';

  @override
  String addSaved(String amount) {
    return 'Added $amount';
  }

  @override
  String get addSaveFailed => 'Could not save this. Try again.';

  @override
  String get addDetails => 'Add name or note';

  @override
  String get addNoteAdded => 'Note added';

  @override
  String get addDetailsTitle => 'Name and note';

  @override
  String get addNameLabel => 'Name (optional)';

  @override
  String get addNoteLabel => 'Note (optional)';

  @override
  String get addDetailsDone => 'Done';

  @override
  String get txnNote => 'Note';

  @override
  String get txnCashPart => 'Cash part of a split';

  @override
  String get txnCategorySheetNoteCashPart =>
      'This also changes the split payment it is part of.';

  @override
  String get sourceStatement => 'Bank statement';

  @override
  String get txnSourceManual => 'Added by you';

  @override
  String txnCategoryChanged(String payee, String category) {
    return 'Saved. Payments to $payee are now $category.';
  }

  @override
  String get txnCategoryFailed => 'Could not save the category. Try again.';

  @override
  String txnCategorySheetNote(String payee) {
    return 'Every payment to $payee will use the category you pick from now on.';
  }

  @override
  String txnCategorySheetNoteIncome(String payee) {
    return 'Next time $payee pays you, Fincy sorts it the same way.';
  }

  @override
  String get importDoneHead => 'You\'re all set';

  @override
  String get importDoneBody => 'Your payments are ready. Welcome to Fincy.';

  @override
  String insightsShareOfMonth(int percent, String month) {
    return '$percent% of $month';
  }

  @override
  String insightsChange(int percent, String month) {
    return '$percent% vs same days of $month';
  }

  @override
  String insightsChangeNone(String month) {
    return 'Nothing in the same days of $month';
  }

  @override
  String insightsChangeUp(int percent, String month) {
    return 'Up $percent percent on the same days of $month';
  }

  @override
  String insightsChangeDown(int percent, String month) {
    return 'Down $percent percent on the same days of $month';
  }

  @override
  String insightsChangeSame(String month) {
    return 'Level with the same days of $month';
  }

  @override
  String get insightsPiesSpent => 'Spending by category';

  @override
  String get insightsPiesReceived => 'Income by payer';

  @override
  String get banksSupportedTitle => 'Make sure your bank is listed';

  @override
  String get banksSupportedBody =>
      'Fincy reads messages from these. Search for yours.';

  @override
  String get banksSupportedRow => 'Supported banks';

  @override
  String get banksSearchHint => 'Search banks';

  @override
  String get banksContinue => 'Continue';

  @override
  String get banksFoundOnPhone => 'Found on your phone';

  @override
  String banksFoundTick(String bank) {
    return '$bank, found on your phone';
  }

  @override
  String banksUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'We saw messages from $count senders we can\'t read yet.',
      one: 'We saw messages from 1 sender we can\'t read yet.',
    );
    return '$_temp0';
  }

  @override
  String get banksRequestUnread => 'Request your bank';

  @override
  String get banksRequest => 'My bank isn\'t listed';

  @override
  String get banksRequestField => 'Bank name';

  @override
  String get banksRequestSend => 'Send request';

  @override
  String banksRequestSent(String bank) {
    return 'Thanks. We\'ll add $bank soon.';
  }

  @override
  String get banksRequestDone => 'Done';

  @override
  String get banksRequestFailed =>
      'Could not send. Try again when you\'re online.';

  @override
  String get banksNoMatchTitle => 'No bank matches';

  @override
  String get banksNoMatchBody =>
      'Check the spelling, or tell us which bank to add.';

  @override
  String get banksKindBank => 'Banks';

  @override
  String get banksKindSmallFinance => 'Small finance banks';

  @override
  String get banksKindPayments => 'Payments banks';

  @override
  String get banksKindWallet => 'Wallets';

  @override
  String get banksKindCard => 'Cards';

  @override
  String get txnSelfTransfer => 'Self-transfer';

  @override
  String get txnCardBill => 'Card bill';

  @override
  String get txnNotTransfer => 'Not a self-transfer';

  @override
  String get txnNotCardBill => 'Not a card bill';

  @override
  String get txnMarkTransfer => 'Mark as self-transfer';

  @override
  String get txnUnsure => 'Fincy isn\'t sure it read this right';

  @override
  String get txnLooksRight => 'Looks right';

  @override
  String txnHeldSpent(String amount, String payee) {
    return 'Fincy read this as money spent: $amount to $payee.';
  }

  @override
  String txnHeldSpentNoPayee(String amount) {
    return 'Fincy read this as money spent: $amount.';
  }

  @override
  String txnHeldReceived(String amount, String payee) {
    return 'Fincy read this as money received: $amount from $payee.';
  }

  @override
  String txnHeldReceivedNoPayee(String amount) {
    return 'Fincy read this as money received: $amount.';
  }

  @override
  String get txnYesSpent => 'Yes, I spent this';

  @override
  String get txnYesReceived => 'Yes, I received this';

  @override
  String txnCategoryChangedCounted(String category) {
    return 'Saved. This payment is now $category and counted in your totals.';
  }

  @override
  String get txnNotPayment => 'Not a payment';

  @override
  String get txnNotPaymentNote => 'Fincy leaves this out of your totals.';

  @override
  String get txnNotPaymentUndo => 'Undo';

  @override
  String get txnFix => 'Fix';

  @override
  String heroUnsure(int count) {
    return '$count unsure';
  }

  @override
  String txnWhyMerchant(String merchant, String category) {
    return '$merchant · $category';
  }

  @override
  String txnWhyPattern(String pattern) {
    return 'Matches your $pattern';
  }

  @override
  String txnWhyScan(String category) {
    return 'From your scan · $category';
  }

  @override
  String get txnWhyRule => 'Your rule';

  @override
  String get txnWhyName => 'Sorted from the shop\'s name';

  @override
  String get txnWhyIncomeWording => 'Sorted from the payment\'s wording';

  @override
  String txnWhyLearned(String category) {
    return 'Like other payees you put in $category';
  }

  @override
  String get txnCategoryJustThis => 'Just this payment';

  @override
  String txnCategoryAlways(String payee) {
    return 'Always for $payee';
  }

  @override
  String get txnCategorySheetNoteOne =>
      'Only this payment changes. Others to the same payee keep their category.';

  @override
  String get txnCategorySheetNoteNoPayee =>
      'This payment has no payee, so only this payment changes.';

  @override
  String get txnCategorySheetNoteManual =>
      'You added this yourself, so only this entry changes.';

  @override
  String txnCategoryChangedOne(String category) {
    return 'Saved. This payment is now $category.';
  }

  @override
  String get txnRowUnsure => 'Unsure';

  @override
  String transactionsCategoriesChip(int count) {
    return '$count categories';
  }

  @override
  String get transactionsPayersChip => 'Selected payers';

  @override
  String get transactionsSelectedChip => 'Selected payments';

  @override
  String get transactionsNeedsReviewChip => 'To review';

  @override
  String get transactionsUnsureOnly => 'Unsure';

  @override
  String get txnSaveFailed => 'Could not save that. Try again.';

  @override
  String patternTitleRides(String days, String part) {
    String _temp0 = intl.Intl.selectLogic(days, {
      'weekday': 'Weekday',
      'weekend': 'Weekend',
      'daily': 'Daily',
      'other': 'Regular',
    });
    String _temp1 = intl.Intl.selectLogic(part, {
      'morning': 'morning',
      'afternoon': 'afternoon',
      'other': 'evening',
    });
    return '$_temp0 $_temp1 rides';
  }

  @override
  String get patternTitleRegularPayee => 'Regular payments';

  @override
  String patternTitleRegularPayeeNamed(String payee) {
    return 'Regular payments to $payee';
  }

  @override
  String get patternTitleRecurring => 'Recurring payments';

  @override
  String patternTitleRecurringNamed(String payee) {
    return 'Recurring payments to $payee';
  }

  @override
  String get patternTitleFoodDelivery => 'Food delivery';

  @override
  String get patternTitleQuickCommerce => 'Quick delivery';

  @override
  String get patternTitleDayParts => 'Daily routine';

  @override
  String patternFactsPayments(int count, String range, String hours) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '$count payment',
    );
    return '$_temp0 · usually $range · $hours';
  }

  @override
  String patternFactsRecurring(int count, String range) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '$count payment',
    );
    return '$_temp0 · usually $range';
  }

  @override
  String patternFactsFood(String orders, String unit, String hours) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'one': 'order',
      'other': 'orders',
    });
    return 'Food delivery: $orders $_temp0 a week, mostly $hours';
  }

  @override
  String patternFactsQuick(String orders, String unit, String amount) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'one': 'order',
      'other': 'orders',
    });
    return 'Quick delivery: $orders $_temp0 a week, usually $amount each';
  }

  @override
  String patternFactsDayParts(String part, int percent, int weekend) {
    String _temp0 = intl.Intl.selectLogic(part, {
      'morning': 'morning',
      'afternoon': 'afternoon',
      'evening': 'evening',
      'other': 'night',
    });
    return 'Most of your spending is in the $_temp0: $percent% of it. $weekend% falls on weekends.';
  }

  @override
  String get patternsTitle => 'Your patterns';

  @override
  String get patternsLoading => 'Looking for your patterns';

  @override
  String get patternsEmptyTitle => 'No patterns yet';

  @override
  String get patternsEmptyMessage =>
      'As you spend, Fincy learns your routines. When it spots one, it asks you here.';

  @override
  String get patternsErrorTitle => 'Could not load your patterns';

  @override
  String get patternsErrorMessage =>
      'Something went wrong on this phone. Try again.';

  @override
  String get patternStatusSuggested => 'Needs your OK';

  @override
  String get patternStatusConfirmed => 'Auto-categorising';

  @override
  String get patternStatusOff => 'Turned off';

  @override
  String patternTagGoesTo(String category) {
    return 'Detected · Goes to $category';
  }

  @override
  String patternTagKind(String kind) {
    return 'Detected · $kind';
  }

  @override
  String patternKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'rides': 'Rides',
      'regularPayee': 'Regular payee',
      'recurring': 'Recurring',
      'foodDelivery': 'Food delivery',
      'quickCommerce': 'Quick delivery',
      'other': 'Daily routine',
    });
    return '$_temp0';
  }

  @override
  String get patternReadCount => 'Count';

  @override
  String get patternReadTypical => 'Typical';

  @override
  String get patternReadAmount => 'Amount';

  @override
  String get patternReadWindow => 'Window';

  @override
  String get patternPickCategory => 'Pick category';

  @override
  String get patternWeekdayInitials => 'MTWTFSS';

  @override
  String get patternYes => 'Yes';

  @override
  String get patternNotThis => 'Not this';

  @override
  String get patternTurnOff => 'Turn off';

  @override
  String get patternsSubtitle =>
      'Habits Fincy noticed on this phone. Confirm once and they sort themselves.';

  @override
  String get patternsGroupAuto => 'Sorting automatically';

  @override
  String get patternsGroupHabits => 'Habits';

  @override
  String get patternsViewAll => 'View all ›';

  @override
  String patternYesCategory(String category) {
    return 'Yes, $category';
  }

  @override
  String inboxPatternTitle(String pattern) {
    return 'New pattern: $pattern';
  }

  @override
  String get inboxPatternBody => 'Open Insights to say yes or no.';

  @override
  String get notifyPatterns => 'Your patterns';

  @override
  String get notifyPatternsSub => 'A routine Fincy wants you to confirm';

  @override
  String get notifySplits => 'Split updates';

  @override
  String get notifySplitsSub =>
      'Invites, new splits and settlements from your people';

  @override
  String get chooserScan => 'Scan to pay';

  @override
  String get settingsScan => 'Scan to pay';

  @override
  String get settingsScanSwitch => 'Scan to pay';

  @override
  String get settingsScanSwitchSub =>
      'Shows Scan to pay on Home and lets the quick gestures open the scanner.';

  @override
  String get settingsScanGuide => 'Set up a quick gesture';

  @override
  String get settingsScanGuideSub => 'Open the scanner with one press';

  @override
  String get settingsScanNote =>
      'Fincy reads the QR code on your phone and hands the payment to your own UPI app. It never makes the payment and never sees your UPI PIN.';

  @override
  String get upiPickerTitle => 'Pay with';

  @override
  String get upiPickerNote => 'You can change this in Settings';

  @override
  String get settingsScanApp => 'Default UPI app';

  @override
  String get settingsScanAppAsk => 'Ask on first scan';

  @override
  String get settingsScanAppNone => 'No UPI app found';

  @override
  String get scanTitle => 'Scan to pay';

  @override
  String get scanHint =>
      'Point the camera at a UPI QR code. Your UPI app opens to pay.';

  @override
  String get scanTorchOn => 'Turn torch on';

  @override
  String get scanTorchOff => 'Turn torch off';

  @override
  String get scanGallery => 'Pick from gallery';

  @override
  String get scanNotUpi => 'This isn\'t a UPI QR';

  @override
  String get scanNoUpiApp => 'No UPI app found';

  @override
  String get scanNoCodeInPicture => 'No QR code found in that picture';

  @override
  String get scanGalleryFailed => 'Couldn\'t read that picture';

  @override
  String get scanStarting => 'Starting the camera';

  @override
  String get scanPermissionTitle => 'Camera access is off';

  @override
  String get scanPermissionMessage =>
      'Fincy uses the camera only to read a UPI QR code. Nothing is saved or sent.';

  @override
  String get scanOpenSettings => 'Open settings';

  @override
  String get scanErrorTitle => 'The camera didn\'t start';

  @override
  String get scanErrorMessage =>
      'Close other apps that use the camera, then try again.';

  @override
  String get scanRetry => 'Try again';

  @override
  String get scanOffTitle => 'Scan to pay is off';

  @override
  String get scanOffMessage => 'Turn it on to scan a UPI QR code with Fincy.';

  @override
  String get scanOffAction => 'Turn on';

  @override
  String get guideTitle => 'Quick gesture';

  @override
  String get guideIntro =>
      'Pick the way that suits your phone. Each one opens the scanner straight away.';

  @override
  String get guideSamsungTitle => 'Samsung';

  @override
  String get guideSamsungBody =>
      'Settings › Advanced features › Side button › Double press › Open app › Fincy › tap the gear › Scan to pay. (One UI 6 or older: it opens Fincy, and the scanner is one tap from Home.)';

  @override
  String get guideNothingTitle => 'Nothing';

  @override
  String get guideNothingBody =>
      'Settings › System › Gestures › Double press power button › App shortcut › Scan to pay.';

  @override
  String get guidePixelTitle => 'Pixel';

  @override
  String get guidePixelBody =>
      'On a Pixel, double press of the power button can only open the camera or your wallet, so Fincy cannot use it. Use the Quick Settings tile or the Fincy home-screen widget instead.';

  @override
  String get guideWidgetTitle => 'Add the Fincy scan widget';

  @override
  String get guideWidgetBody =>
      'Long-press an empty spot on your home screen, tap Widgets, find Fincy and drag Scan to pay onto the screen.';

  @override
  String get guideTileTitle => 'Quick Settings tile';

  @override
  String get guideTileBody =>
      'Add the Scan to pay tile: swipe down twice, tap the pencil, and drag it into your tiles.';

  @override
  String get guideShortcutTitle => 'Long-press the Fincy icon';

  @override
  String get guideShortcutBody =>
      'Long-press the Fincy icon on your home screen or app list and tap Scan to pay.';

  @override
  String get guideIphoneTitle => 'iPhone';

  @override
  String get guideIphoneBody =>
      'Settings › Accessibility › Touch › Back Tap, then pick the Scan to pay shortcut. Or set the Action button to Shortcuts › Scan to pay.';

  @override
  String get compareTitle => 'Compare';

  @override
  String get compareTabMonthSoFar => 'Month so far';

  @override
  String get compareTabFullMonth => 'Full month';

  @override
  String get compareTabMore => 'More';

  @override
  String get comparePeriodAverage3 => '3-month average';

  @override
  String get comparePeriodAverage6 => '6-month average';

  @override
  String get comparePeriodLastYear => 'Same month last year';

  @override
  String get comparePeriodCustom => 'Custom';

  @override
  String get compareCustomHelp => 'Pick the dates';

  @override
  String get compareLockedTitle => 'More ways to compare are on Premium';

  @override
  String get compareLockedBenefit =>
      'Set this month against a 3 or 6-month average, the same month last year, or dates you pick.';

  @override
  String get compareChipFree => 'Last month';

  @override
  String get compareChipPremium => 'Averages and dates';

  @override
  String get compareFilterCategories => 'All categories';

  @override
  String get compareFilterPayee => 'People and shops';

  @override
  String get compareFilterBank => 'All banks';

  @override
  String get compareFilterMethod => 'Any method';

  @override
  String get compareMethodOther => 'Other methods';

  @override
  String get compareFilterDay => 'Every day';

  @override
  String get compareFilterTime => 'Any time';

  @override
  String get compareSheetCategory => 'Category';

  @override
  String get compareSheetPayee => 'Paid to';

  @override
  String get compareSheetBank => 'Bank';

  @override
  String get compareSheetMethod => 'Paid with';

  @override
  String get compareSheetDay => 'Days';

  @override
  String get compareSheetTime => 'Time of day';

  @override
  String get comparePayeePeople => 'People';

  @override
  String get comparePayeeShops => 'Shops';

  @override
  String get compareDayWeekdays => 'Weekdays';

  @override
  String get compareDayWeekends => 'Weekends';

  @override
  String get compareTimeMorning => 'Morning, 6am to 12pm';

  @override
  String get compareTimeAfternoon => 'Afternoon, 12pm to 6pm';

  @override
  String get compareTimeEvening => 'Evening, 6pm to 12am';

  @override
  String get compareTimeNight => 'Night, 12am to 6am';

  @override
  String compareRangeDays(String from, String to, String month) {
    return '$from–$to $month';
  }

  @override
  String compareRangeAcross(String from, String to) {
    return '$from – $to';
  }

  @override
  String compareSoFar(String month) {
    return '$month so far';
  }

  @override
  String compareAverageLabel(String count) {
    return '$count-month average';
  }

  @override
  String compareRingVs(String then) {
    return 'vs $then';
  }

  @override
  String get compareNoEarlier => 'No earlier spending to compare';

  @override
  String compareRingUp(String now, String percent, String then) {
    return '$now now, $percent percent more than $then before';
  }

  @override
  String compareRingDown(String now, String percent, String then) {
    return '$now now, $percent percent less than $then before';
  }

  @override
  String compareRingSame(String now, String then) {
    return '$now now, the same as $then before';
  }

  @override
  String compareRingNoThen(String now) {
    return '$now now, with nothing to compare against before';
  }

  @override
  String get compareDayTitle => 'Day by day';

  @override
  String compareDayDot(String amount) {
    return 'each dot $amount';
  }

  @override
  String get compareDaySemantics =>
      'Daily spend, this period and the earlier one';

  @override
  String get compareCategoryTitle => 'By category';

  @override
  String get compareNew => 'New';

  @override
  String compareNowThen(String now, String then) {
    return '$now now · $then before';
  }

  @override
  String compareRowSemantics(
    String category,
    String change,
    String now,
    String then,
  ) {
    return '$category, $change, $now now, $then before';
  }

  @override
  String get compareEmptyTitle => 'Nothing to compare yet';

  @override
  String get compareEmptyMessage =>
      'There is no spending in either period with these filters.';

  @override
  String get compareEmptyUnfilteredMessage =>
      'There is no spending in either period.';

  @override
  String get compareAverageShortMessage =>
      'An average needs a full month of payments before this one.';

  @override
  String get compareLoading => 'Comparing your spending';

  @override
  String get compareErrorTitle => 'Could not compare your spending';

  @override
  String get saveTitle => 'Save more';

  @override
  String get saveHeroLabel => 'You could keep';

  @override
  String get saveHeroUnit => '/ month';

  @override
  String saveHeroSemantics(String amount) {
    return 'You could keep $amount a month';
  }

  @override
  String saveGaugeNow(int percent) {
    return 'from $percent%';
  }

  @override
  String saveGaugeOver(int percent) {
    return '$percent% over';
  }

  @override
  String saveGaugeNowOver(int percent) {
    return 'from $percent% over';
  }

  @override
  String saveGaugeSemantics(int now, int reach) {
    return 'Savings rate $now percent now, $reach percent with the changes';
  }

  @override
  String saveGaugeText(int now, int count, int reach) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count small changes',
      one: 'One small change',
    );
    return 'Last month you kept $now% of what you received. $_temp0 from your own payments would take it to $reach%.';
  }

  @override
  String saveGaugeTextCut(int over, int count, int reach) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count small changes',
      one: 'One small change',
    );
    return 'Last month you spent $over% more than you received. $_temp0 from your own payments would cut that to $reach%.';
  }

  @override
  String saveGaugeTextKeep(int over, int count, int reach) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count small changes',
      one: 'One small change',
    );
    return 'Last month you spent $over% more than you received. $_temp0 from your own payments would have you keeping $reach%.';
  }

  @override
  String get saveSeePayments => 'See the payments';

  @override
  String get saveNotForMe => 'Not for me';

  @override
  String saveLockedSummary(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more tips',
      one: '1 more tip',
    );
    return '$_temp0 · $amount a month';
  }

  @override
  String get saveLoading => 'Working out your tips';

  @override
  String get saveErrorTitle => 'Could not work out your tips';

  @override
  String get saveErrorMessage =>
      'Something went wrong reading the data on this phone.';

  @override
  String get saveNoFreeTips =>
      'No free tips are left this month. They open again next month.';

  @override
  String get saveEmptyTitle => 'Nothing to suggest yet';

  @override
  String get saveEmptyMessage =>
      'Fincy looks for habits in four weeks of your payments. Tips show here once there is enough, and a tip you dismiss does not come back.';

  @override
  String get saveTipFoodTitle => 'Fewer food delivery orders';

  @override
  String saveTipFoodWhy(int count, String total, String each) {
    return '$count orders in the last 4 weeks, $total in all, about $each each.';
  }

  @override
  String get saveTipSmallTitle => 'Small payments add up';

  @override
  String saveTipSmallWhy(int count, String total) {
    return '$count payments under ₹100 in the last 4 weeks, $total in all.';
  }

  @override
  String saveTipSubscriptionTitle(String name) {
    return 'Is $name still worth it?';
  }

  @override
  String saveTipSubscriptionWhy(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: '1 month',
    );
    return '$amount goes out each month, seen in $_temp0.';
  }

  @override
  String get saveTipWeekendTitle => 'Weekends cost more than weekdays';

  @override
  String saveTipWeekendWhy(String weekend, String weekday) {
    return 'About $weekend a day on weekends against $weekday a day on weekdays, over the last 4 weeks.';
  }

  @override
  String saveTipCategoryTitle(String category) {
    return '$category is above your usual';
  }

  @override
  String saveTipCategoryWhy(int count, String total, String average) {
    return '$count payments, $total in the last 4 weeks. Your usual is $average.';
  }

  @override
  String get saveTipSalaryTitle =>
      'Your first week after salary is the heaviest';

  @override
  String saveTipSalaryWhy(int cycles, String first, String later) {
    String _temp0 = intl.Intl.pluralLogic(
      cycles,
      locale: localeName,
      other: '$cycles salaries',
      one: 'salary',
    );
    return 'Over your last $_temp0 the first week cost about $first and a later week about $later.';
  }

  @override
  String get saveTipCabsTitle => 'Cabs where the metro runs';

  @override
  String saveTipCabsWhy(
    int cabCount,
    String cabFare,
    int metroCount,
    String metroFare,
  ) {
    return '$cabCount cab rides at about $cabFare each, and $metroCount metro trips at about $metroFare each.';
  }

  @override
  String get saveTipLateTitle => 'Late-night orders';

  @override
  String saveTipLateWhy(int count, String total) {
    return '$count orders after 11 pm in the last 4 weeks, $total in all.';
  }

  @override
  String insightsDayRange(int last, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      last,
      locale: localeName,
      other: '1–$last $month',
      one: '1 $month',
    );
    return '$_temp0';
  }

  @override
  String insightsPaceLess(String amount, String range) {
    return '$amount less than $range';
  }

  @override
  String insightsPaceMore(String amount, String range) {
    return '$amount more than $range';
  }

  @override
  String insightsPaceSame(String range) {
    return 'Same as $range';
  }

  @override
  String insightsPaceNone(String range) {
    return 'Nothing spent in $range to compare';
  }

  @override
  String insightsPaceForecast(String amount) {
    return 'On pace for $amount';
  }

  @override
  String get insightsTopSpendsTitle => 'Top spends this month';

  @override
  String get insightsTopSpendsEmptyTitle => 'No spending yet';

  @override
  String get insightsTopSpendsEmptyMessage =>
      'Payments you make this month will rank here.';

  @override
  String insightsTopSpendMeta(String category, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$category · $_temp0';
  }

  @override
  String get insightsTopSpendUnnamed => 'Unnamed payments';

  @override
  String get insightsSaveEyebrow => 'Save more';

  @override
  String insightsSaveAmount(String amount) {
    return '$amount / month';
  }

  @override
  String insightsSaveFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'you could keep, from $count small changes',
      one: 'you could keep, from 1 small change',
    );
    return '$_temp0';
  }

  @override
  String get insightsSaveEmptyTitle => 'No savings tips yet';

  @override
  String get insightsSaveEmptyMessage =>
      'No tips right now. Fincy looks at your last four weeks of payments.';

  @override
  String insightsSaveRate(int rate, int reach) {
    return 'Keeping $rate% of last month\'s income, could reach $reach%';
  }

  @override
  String get insightsSaveOver => 'over';

  @override
  String insightsSaveRateOnly(int rate) {
    return 'Keeping $rate% of last month\'s income';
  }

  @override
  String insightsSaveOverOnly(int over) {
    return 'Spent $over% more than last month\'s income';
  }

  @override
  String insightsSaveOverCut(int over, int reach) {
    return 'Spent $over% more than last month\'s income, could cut that to $reach%';
  }

  @override
  String insightsSaveOverKeep(int over, int reach) {
    return 'Spent $over% more than last month\'s income, could keep $reach%';
  }

  @override
  String get insightsCompareTile => 'Compare';

  @override
  String insightsCompareChange(String change, String month) {
    return 'Spending $change vs same days of $month';
  }

  @override
  String insightsCompareNone(String month) {
    return 'Nothing spent on the same days of $month to compare';
  }

  @override
  String get insightsHabitsTile => 'Your habits';

  @override
  String get insightsHabitsSub => 'When you spend';

  @override
  String insightsHabitsSubConfirm(int count) {
    return 'When you spend · $count to confirm';
  }

  @override
  String get insightsHabitsEmpty => 'No payments to chart yet';

  @override
  String insightsHabitsBadge(int count) {
    return '$count to confirm';
  }

  @override
  String get habitsTitle => 'Your habits';

  @override
  String get habitsLoading => 'Looking at your habits';

  @override
  String get habitsErrorTitle => 'Could not load your habits';

  @override
  String get habitsErrorMessage =>
      'Something went wrong on this phone. Try again.';

  @override
  String get habitsHeatTitle => 'When you spend';

  @override
  String get habitsHeatRange => 'last 3 months';

  @override
  String get habitsHeatEmpty => 'No spending in the last 3 months yet.';

  @override
  String get habitsAxisMorning => '6 am';

  @override
  String get habitsAxisNoon => 'Noon';

  @override
  String get habitsAxisEvening => '6 pm';

  @override
  String get habitsAxisMidnight => '12 am';

  @override
  String habitsHeatSemantics(String when) {
    return 'Spending by weekday and time of day. Peak: $when.';
  }

  @override
  String habitsPeak(String when, String category) {
    return 'Peak: $when · mostly $category';
  }

  @override
  String habitsPeakWhen(String day, String hours) {
    return '$day $hours';
  }

  @override
  String get habitsSalaryTitle => 'After salary day';

  @override
  String habitsSalaryShare(String date) {
    return 'of what you spent in the 4 weeks after your $date salary went in the first week';
  }

  @override
  String get habitsSalaryEmpty => 'Fincy hasn\'t spotted a regular salary yet.';

  @override
  String habitsSalarySemantics(int percent, String weeks) {
    return '$percent percent in the first week. $weeks';
  }

  @override
  String habitsWeekLabel(int n) {
    return 'W$n';
  }

  @override
  String habitsWeekSemantics(int n, String amount) {
    return 'Week $n $amount';
  }

  @override
  String habitsPatternsConfirm(int count) {
    return '$count to confirm';
  }

  @override
  String get habitsPatternsViewAll => 'View all';

  @override
  String get habitsPatternsNone => 'Nothing needs your OK right now.';

  @override
  String habitFactsBiggestDay(String weekday) {
    return 'of your spending lands on ${weekday}s';
  }

  @override
  String get habitFactsMedian => 'your typical payment';

  @override
  String get habitFactsPeople => 'goes to people, not shops';

  @override
  String txnTypeIncomeGuess(String category) {
    return '$category?';
  }

  @override
  String txnLooksLike(String category) {
    return 'Looks like $category';
  }

  @override
  String get txnGuessYes => 'Yes';

  @override
  String txnConfirmCategory(String category) {
    return 'Confirm $category';
  }

  @override
  String get txnTypeCheck => 'Check this';

  @override
  String txnTypeSpendPattern(String category) {
    return '$category · your pattern';
  }

  @override
  String txnTypeSpendManual(String category) {
    return '$category · Added by you';
  }

  @override
  String txnRowWhen(String when) {
    return '· $when';
  }

  @override
  String txnRowSemantics(String payee, String type, String when) {
    return '$payee, $type, $when';
  }

  @override
  String txnRowSemanticsReceived(String payee, String type, String when) {
    return '$payee, received, $type, $when';
  }

  @override
  String txnWhyLearnedIncome(String category) {
    return 'Like earlier payments you sorted as $category';
  }

  @override
  String categoryChoicesNoMatch(String query) {
    return 'No category matches \"$query\"';
  }

  @override
  String get calendarTitle => 'Calendar';

  @override
  String calendarMonthTitle(String month, String year) {
    return '$month $year';
  }

  @override
  String calendarCardLabel(String month, String amount) {
    return '$month, $amount spent. Opens the calendar';
  }

  @override
  String calendarCardLabelMasked(String month) {
    return '$month. Opens the calendar';
  }

  @override
  String calendarWeekSpan(String start, String end) {
    return '$start–$end';
  }

  @override
  String calendarBusiestDate(String weekday, String day, String month) {
    return '$weekday $day $month';
  }

  @override
  String calendarBusiestDay(String date, String amount) {
    return 'Busiest day: $date · $amount';
  }

  @override
  String calendarBusiestDayMasked(String date) {
    return 'Busiest day: $date';
  }

  @override
  String calendarCardLabelBusiest(
    String month,
    String amount,
    String date,
    String peak,
  ) {
    return '$month, $amount spent. Busiest day $date, $peak. Opens the calendar';
  }

  @override
  String get calendarPrevMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarNoSpending => 'No spending';

  @override
  String get calendarDayFuture => 'This day is still to come';

  @override
  String calendarDayTitle(String weekday, String day, String month) {
    return '$weekday, $day $month';
  }

  @override
  String calendarDaySpent(String date, String amount) {
    return '$date, $amount spent';
  }

  @override
  String calendarDayNone(String date) {
    return '$date, no spending';
  }

  @override
  String calendarDayHidden(String date) {
    return '$date';
  }

  @override
  String get notifAccessTitle => 'Read payment notifications';

  @override
  String get notifAccessApps =>
      'payment, bank and shopping apps such as Google Pay, PhonePe, Paytm and Amazon';

  @override
  String notifAccessReads(String apps) {
    return 'Fincy reads notifications from $apps, to catch payments with no SMS.';
  }

  @override
  String get notifAccessIgnores =>
      'It ignores all other apps, your chats and one-time passwords (OTPs). It does not read SMS this way.';

  @override
  String get notifAccessStays =>
      'The text of notifications never leaves your phone. You can switch this off any time in Android settings.';

  @override
  String get notifAccessGmail =>
      'When the Gmail app shows a new email, Fincy checks your linked Gmail for bank emails. It does not read the Gmail notification itself.';

  @override
  String get notifAccessAllow => 'Allow notification access';

  @override
  String get notifAccessNotNow => 'Not now';

  @override
  String get notifAccessOpenNote =>
      'Android opens a settings screen. Switch Fincy on there, then come back.';

  @override
  String get settingsPaymentNotificationsOn => 'On';

  @override
  String get settingsPaymentNotificationsOff => 'Off';

  @override
  String get settingsPaymentNotificationsStatusOn =>
      'Notification access is on';

  @override
  String get settingsPaymentNotificationsStatusOff =>
      'Notification access is off';

  @override
  String get settingsPaymentNotificationsOpen => 'Open Android settings';

  @override
  String get emailTitle => 'Read bank emails on this phone';

  @override
  String get emailReads =>
      'Only bank and card alert emails, found by the sender address. Your other mail is never opened.';

  @override
  String get emailStays =>
      'Everything is processed on this phone. Only transaction details are kept; the email text never leaves it.';

  @override
  String get emailUnlinkNote =>
      'You can unlink Gmail any time in Settings. Google will ask for read-only access to your mail next.';

  @override
  String get emailLink => 'Link Gmail';

  @override
  String get emailNotNow => 'Not now';

  @override
  String get emailCancelled =>
      'Gmail was not linked. You can try again, or continue without it.';

  @override
  String get emailFailed => 'Could not link Gmail. Try again.';

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsEmailLinked => 'Linked';

  @override
  String get settingsEmailNotLinked => 'Not linked';

  @override
  String get emailLoading => 'Checking your Gmail link';

  @override
  String emailLinkedAs(String email) {
    return 'Linked: $email';
  }

  @override
  String emailLastSync(String when) {
    return 'Last synced $when';
  }

  @override
  String get emailNeverSynced => 'Not synced yet';

  @override
  String emailSyncing(int count) {
    return 'Reading bank emails: $count so far';
  }

  @override
  String get emailSyncNow => 'Sync now';

  @override
  String get emailReconnect => 'Reconnect Gmail';

  @override
  String get emailReconnectNote =>
      'Gmail access has ended, so new bank emails are not being read. Reconnect to carry on. Nothing you have is lost.';

  @override
  String get emailOfflineNote =>
      'Could not reach Gmail. Fincy tries again the next time you open it.';

  @override
  String get emailUnreachableNote =>
      'Gmail can\'t be reached right now. Fincy tries again the next time you open it.';

  @override
  String get emailUnlinkUnconfirmed =>
      'Gmail is unlinked on this phone, but Google could not confirm it. Also remove Fincy at myaccount.google.com/permissions.';

  @override
  String get emailSendersTitle => 'Bank senders';

  @override
  String get emailSendersNote =>
      'Fincy reads mail from these senders and the banks it already knows. Add one if your bank is missing.';

  @override
  String get emailSenderAdd => 'Add a sender';

  @override
  String get emailSenderAddAction => 'Add';

  @override
  String get emailSenderInvalid => 'Enter an address like alerts@yourbank.com';

  @override
  String emailSenderRemove(String address) {
    return 'Remove $address';
  }

  @override
  String get emailSenderNone => 'No senders added.';

  @override
  String get emailUnlink => 'Unlink Gmail';

  @override
  String get emailUnlinkTitle => 'Unlink Gmail?';

  @override
  String get emailUnlinkMessage =>
      'Fincy stops reading your mail and Google is told to end its access. Transactions already found stay unless you choose to remove them.';

  @override
  String get emailUnlinkRemove =>
      'Also remove transactions found only in email';

  @override
  String get emailUnlinkConfirm => 'Unlink';

  @override
  String patternGoesTo(String category) {
    return 'Goes to $category';
  }

  @override
  String txnTypeLinked(int count) {
    return 'Linked · $count payments';
  }

  @override
  String get txnTypeLinkedPlain => 'Linked';

  @override
  String get linkedSettledPrefix => 'Settled · ';

  @override
  String get linkedChip => 'Linked?';

  @override
  String get linkedKeepSeparate => 'Keep separate';

  @override
  String linkedReviewPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '$count payment',
    );
    return '$_temp0';
  }

  @override
  String get linkedKeepSeparateSub => 'Count on their own';

  @override
  String get linkedUnclub => 'Unclub';

  @override
  String linkedDeckSemantics(String payee, int count, String net) {
    return '$payee, $count payments that look like one, net $net. Opens the group.';
  }

  @override
  String linkedDeckSemanticsMasked(String payee, int count) {
    return '$payee, $count payments that look like one, amount hidden. Opens the group.';
  }

  @override
  String linkedMiniEyebrow(String range, int count) {
    return '$range · $count';
  }

  @override
  String get linkedNetCaption => 'net';

  @override
  String get linkedSectionTitle => 'Linked payments?';

  @override
  String linkedSeeAll(int count) {
    return 'See all $count';
  }

  @override
  String linkedMore(int count) {
    return '+$count more';
  }

  @override
  String linkedCardSemantics(String payee, int count) {
    return '$payee, $count payments that look like one';
  }

  @override
  String get linkedGroupTitle => 'Linked payments';

  @override
  String get linkedSuggestedNote => 'Counted on their own until you decide.';

  @override
  String get linkedClubbedNote => 'Counted once, as the net.';

  @override
  String get linkedSeparateNote =>
      'Kept separate. Each payment counts on its own.';

  @override
  String get linkedNoSuggestions => 'Nothing to decide right now.';

  @override
  String get linkedNotFoundTitle => 'Group not found';

  @override
  String get linkedNotFoundMessage => 'This group of payments is gone.';

  @override
  String linkedTagSuggested(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Linked? · $count payments · $_temp0';
  }

  @override
  String linkedTagClubbed(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Linked · $count payments · $_temp0';
  }

  @override
  String linkedNetReceived(String amount) {
    return 'Net $amount received';
  }

  @override
  String linkedNetPaid(String amount) {
    return 'Net $amount paid';
  }

  @override
  String linkedNetSettled(String amount) {
    return 'Settled $amount';
  }

  @override
  String linkedClubCount(int count) {
    return 'Club $count';
  }

  @override
  String get linkedPickTwo => 'Keep at least 2 payments ticked to club them.';

  @override
  String get linkedAddPayment => 'Add payment';

  @override
  String get linkedAddTitle => 'Add a payment';

  @override
  String get linkedAddNone =>
      'No other payment with this person within 7 days.';

  @override
  String get linkedRemovePayment => 'Remove from group';

  @override
  String openPaymentSemantics(String label) {
    return 'Open payment $label';
  }

  @override
  String get linkedTickSemantics => 'Include this payment';

  @override
  String get linkedAddSemantics => 'Add this payment to the group';

  @override
  String get linkedCardTitle => 'These look like one payment';

  @override
  String get linkedNet => 'Net';

  @override
  String get linkedPaymentsHeader => 'Payments';

  @override
  String linkedCaptionReceived(int count, String range) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return 'net received · $_temp0 · $range';
  }

  @override
  String linkedCaptionPaid(int count, String range) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return 'net paid · $_temp0 · $range';
  }

  @override
  String linkedCaptionSettled(int count, String range) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return 'settled · $_temp0 · $range';
  }

  @override
  String get linkedCaptionNone => 'No payments ticked';

  @override
  String get linkedTotalReceived => 'Received';

  @override
  String get linkedTotalPaid => 'Paid';

  @override
  String get linkedPaymentsIn => 'Payments in this group';

  @override
  String get linkedSelectAll => 'Select all';

  @override
  String get linkedDeselectAll => 'Deselect all';

  @override
  String linkedReceivedFrom(String name) {
    return 'Received from $name';
  }

  @override
  String linkedPaidTo(String name) {
    return 'Paid to $name';
  }

  @override
  String linkedPaymentWhen(String date, String time) {
    return '$date · $time';
  }

  @override
  String get linkedSourceUpi => 'UPI';

  @override
  String get linkedSourceSms => 'SMS';

  @override
  String get linkedSourceStatement => 'Statement';

  @override
  String get linkedSourceEmail => 'Email';

  @override
  String get linkedSourceNotification => 'Notification';

  @override
  String get linkedSourceManual => 'Manual';

  @override
  String linkedClubPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return 'Club $_temp0';
  }

  @override
  String get linkedPickTwoMore => 'Pick 2 or more';

  @override
  String get categorySearchHint => 'Search or create a category';

  @override
  String categoryCreateFromSearch(String name) {
    return 'Create “$name”';
  }

  @override
  String get categoryFincysGuess => 'Fincy\'s guess';

  @override
  String categorySheetFor(String payee, String amount, String date) {
    return 'For $payee · $amount · $date';
  }

  @override
  String get categoryYours => 'Your categories';

  @override
  String get categoryNew => 'New category';

  @override
  String get categoryYoursTitle => 'Your categories';

  @override
  String get categoryYoursEmpty =>
      'None yet. Make one for something you spend on that is not listed.';

  @override
  String get categoryBuiltInTitle => 'Built in';

  @override
  String get categoryEditorNewTitle => 'New category';

  @override
  String get categoryEditorEditTitle => 'Edit category';

  @override
  String get categoryNameLabel => 'Name';

  @override
  String categoryNameCounter(int count, int max) {
    return '$count of $max';
  }

  @override
  String get categoryIconTitle => 'Icon';

  @override
  String get categoryColourTitle => 'Colour';

  @override
  String categoryIconOption(int n) {
    return 'Icon $n';
  }

  @override
  String categoryColourOption(int n) {
    return 'Colour $n';
  }

  @override
  String get categorySave => 'Save';

  @override
  String get categoryErrorEmpty => 'Give it a name.';

  @override
  String get categoryErrorTooLong => 'Use 24 characters or fewer.';

  @override
  String get categoryErrorDuplicate =>
      'You already have a category with that name.';

  @override
  String categoryEditTooltip(String name) {
    return 'Edit $name';
  }

  @override
  String categoryDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get categoryDeleteMessage =>
      'Its payments, rules and budget move to the category you pick.';

  @override
  String get categoryMoveToTitle => 'Move them to';

  @override
  String get categoryDeleteAction => 'Delete category';

  @override
  String categoryDeleteTooltip(String name) {
    return 'Delete $name';
  }

  @override
  String get linkedReviewTitle => 'Review linked payments';

  @override
  String get linkedReviewButton => 'Review';

  @override
  String get linkedReviewButtonSemantics => 'Review linked payments one by one';

  @override
  String linkedReviewCounter(int current, int total) {
    return '$current of $total';
  }

  @override
  String get linkedReviewDoneTitle => 'All linked payments reviewed';

  @override
  String linkedReviewDoneCounts(int clubbed, int kept) {
    return '$clubbed clubbed · $kept kept separate';
  }

  @override
  String get linkedReviewDone => 'Done';

  @override
  String get justPaidTitle => 'Just paid';

  @override
  String justPaidLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n cards left',
      one: '1 card left',
    );
    return '$_temp0';
  }

  @override
  String get justPaidFullView => 'Full view';

  @override
  String justPaidGuessTag(String reason) {
    return 'Fincy\'s guess · $reason';
  }

  @override
  String get justPaidNoGuess => 'No guess yet';

  @override
  String get justPaidWhatWasIt => 'What was it?';

  @override
  String justPaidCategoryQuestion(String category) {
    return '$category?';
  }

  @override
  String get justPaidYes => 'Yes';

  @override
  String get justPaidChange => 'Change';

  @override
  String get justPaidSplit => 'Split';

  @override
  String get justPaidSplitThis => 'Split this';

  @override
  String get justPaidPick => 'Pick a category';

  @override
  String get justPaidPickFirst => 'Pick a category first';

  @override
  String get justPaidLater => 'Later';

  @override
  String get justPaidBackOfStack => 'Back of the stack';

  @override
  String justPaidEveryPayee(String payee) {
    return 'Every $payee payment';
  }

  @override
  String justPaidUseForEvery(String payee) {
    return 'Use for every $payee payment';
  }

  @override
  String justPaidBackSubtitle(String amount, String when) {
    return '$amount · $when';
  }

  @override
  String justPaidWhatWas(String payee) {
    return 'What was $payee?';
  }

  @override
  String get justPaidMore => 'More';

  @override
  String justPaidWhyWord(String word) {
    return 'Name has “$word”';
  }

  @override
  String get justPaidWhyPerson => 'Looks like a person';

  @override
  String justPaidAnsweredAlways(String payee, String category) {
    return '$payee is $category. Every $payee payment from now on.';
  }

  @override
  String justPaidAnsweredOnce(String payee, String category) {
    return 'This $payee payment is $category.';
  }

  @override
  String get justPaidUndo => 'Undo';

  @override
  String get justPaidSwipeHint => 'Swipe right for yes, left for later';

  @override
  String get justPaidAllCaughtUp => 'All caught up';

  @override
  String justPaidAllCaughtUpBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments sorted.',
      one: '1 payment sorted.',
      zero: 'Nothing left to sort.',
    );
    return '$_temp0';
  }

  @override
  String justPaidAllCaughtUpRules(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n payments sorted. Fincy will sort new payments to these payees the same way.',
      one:
          '1 payment sorted. Fincy will sort new payments to these payees the same way.',
    );
    return '$_temp0';
  }

  @override
  String get justPaidBackHome => 'Back to Home';

  @override
  String get justPaidCloseLabel => 'Close Just paid';

  @override
  String justPaidProgressLabel(int answered, int total) {
    return '$answered of $total sorted';
  }

  @override
  String get justPaidActionYes => 'Yes, use Fincy\'s guess';

  @override
  String get justPaidActionLater => 'Later, move to the back of the stack';

  @override
  String get justPaidOpenHint => 'Opens in Full view';

  @override
  String get justPaidActionChange => 'Change the category';

  @override
  String justPaidSubLine(String bank, String method, String when) {
    return '$bank · $method · $when';
  }

  @override
  String justPaidSubLineNoBank(String method, String when) {
    return '$method · $when';
  }

  @override
  String justPaidSubLineMany(
    String bank,
    String method,
    String when,
    int count,
  ) {
    return '$bank · $method · $when · $count payments';
  }

  @override
  String justPaidSubLineNoBankMany(String method, String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$method · $when · $_temp0';
  }

  @override
  String get justPaidYesterday => 'Yesterday';

  @override
  String get alertChannelName => 'Payment alerts';

  @override
  String alertSummaryTitle(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments today · $amount',
      one: '1 payment today · $amount',
    );
    return '$_temp0';
  }

  @override
  String get alertSwipeAccept => 'Swipe to accept';

  @override
  String get alertSwipeDismiss => 'Swipe to dismiss';

  @override
  String get alertPublicText => 'New payment';

  @override
  String alertBalanceMore(String amount, String bank, String account) {
    return 'Fincy noticed $amount more in $bank ••$account';
  }

  @override
  String alertBalanceLess(String amount, String bank, String account) {
    return 'Fincy noticed $amount less in $bank ••$account';
  }

  @override
  String alertBalanceHidden(String bank, String account) {
    return 'Fincy noticed money in $bank ••$account it didn\'t see';
  }

  @override
  String get alertBalanceBody => 'Tap to check';

  @override
  String get alertBalancePublic => 'Fincy · Balance check';

  @override
  String get alertNotSorted => 'Not sorted yet';

  @override
  String alertTitle(String amount, String payee) {
    return '$amount to $payee';
  }

  @override
  String alertSortedAs(String category) {
    return 'Sorted as $category';
  }

  @override
  String alertLooksLike(String category) {
    return 'Looks like $category';
  }

  @override
  String alertYes(String category) {
    return 'Yes, $category';
  }

  @override
  String get alertSplit => 'Split';

  @override
  String get alertChangeCategory => 'Change category';

  @override
  String get todayTitle => 'Today\'s transactions';

  @override
  String todayCount(int n, String amount) {
    return '$n left · $amount';
  }

  @override
  String todaySortedByFincy(String category) {
    return '$category · sorted by Fincy';
  }

  @override
  String todaySortedByYou(String category) {
    return '$category · sorted by you';
  }

  @override
  String get todayLooksRight => 'Looks right';

  @override
  String todayAnsweredYes(String payee, String category) {
    return '$payee is $category.';
  }

  @override
  String get todayAllCaughtUp => 'All caught up for today';

  @override
  String todayAllCaughtUpBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments sorted here. New payments show up here.',
      one: '1 payment sorted here. New payments show up here.',
      zero: 'Nothing left from today. New payments show up here.',
    );
    return '$_temp0';
  }

  @override
  String get todayCloseLabel => 'Close Today\'s transactions';

  @override
  String get settingsPaymentAlerts => 'Payment alerts';

  @override
  String get settingsPaymentAlertsSub =>
      'A notification for each payment, with Split and Change';

  @override
  String get settingsPaymentAlertsDenied => 'Allow notifications in Settings';

  @override
  String get settingsPaymentAlertsOpen => 'Open settings';

  @override
  String get settingsPaymentAlertsSmsTitle => 'Read new bank SMS for alerts';

  @override
  String get settingsPaymentAlertsContinue => 'Continue';

  @override
  String get settingsPaymentAlertsNeedsSms =>
      'Alerts for bank SMS need SMS permission';

  @override
  String get settingsPaymentAlertsAllow => 'Allow';

  @override
  String get settingsPaymentAlertsNeedsAccess =>
      'Notification access is needed for instant alerts';

  @override
  String get settingsPaymentAlertsAllowAccess => 'Allow';

  @override
  String get settingsNotificationAccessOpen => 'Open Notification access';

  @override
  String get homeNotifNudgeMessage =>
      'Get instant payment alerts · Turn on Notification access';

  @override
  String get homeNotifNudgeAction => 'Allow';

  @override
  String get homeNotifNudgeDismiss => 'Hide for 7 days';

  @override
  String get popupUnlockReason => 'Unlock to continue';

  @override
  String get popupSignInToSplit => 'Sign in to split';

  @override
  String get popupSignInToChange => 'Sign in to change the category';

  @override
  String get popupOpenFincy => 'Open Fincy';

  @override
  String get popupSaveFailed => 'Could not save. Try again.';

  @override
  String get popupDone => 'Done';

  @override
  String get popupClose => 'Close';

  @override
  String periodRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String periodDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String justPaidPeriodTitle(String period) {
    return 'Categorise $period';
  }

  @override
  String uncategorisedLineMessage(int count, String period) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 left to categorise in $period';
  }

  @override
  String get uncategorisedLineAction => 'Categorise';

  @override
  String get splitHowTitle => 'How to split';

  @override
  String get splitPaidBy => 'Paid by';

  @override
  String get splitHowYouEqually => 'Paid by you · split equally';

  @override
  String splitHowSummary(String payer, String type) {
    return 'Paid by $payer · $type';
  }

  @override
  String get splitTypeEqually => 'split equally';

  @override
  String get splitTypeExact => 'by exact amounts';

  @override
  String get splitTypePercent => 'by percentages';

  @override
  String get splitTypeShares => 'by shares';

  @override
  String get splitTypeAdjust => 'with adjustments';

  @override
  String get splitTabEqually => 'Equally';

  @override
  String get splitTabExact => 'Exact amounts';

  @override
  String get splitTabPercent => 'Percentages';

  @override
  String get splitTabShares => 'Shares';

  @override
  String get splitTabAdjust => 'Adjustments';

  @override
  String splitLeftPaise(String amount) {
    return '$amount left';
  }

  @override
  String splitOverPaise(String amount) {
    return '$amount over';
  }

  @override
  String splitLeftPercent(String percent) {
    return '$percent% left';
  }

  @override
  String splitOverPercent(String percent) {
    return '$percent% over';
  }

  @override
  String get splitNeedShare => 'Give at least one person a share';

  @override
  String get splitBelowZero => 'A share can\'t go below ₹0';

  @override
  String get splitQuickYouPaid => 'You paid, split equally';

  @override
  String get splitQuickYouOwed => 'You are owed the full amount';

  @override
  String splitQuickTheyPaid(String name) {
    return '$name paid, split equally';
  }

  @override
  String splitQuickTheyOwed(String name) {
    return '$name is owed the full amount';
  }

  @override
  String splitQuickOwes(String name, String amount) {
    return '$name owes $amount';
  }

  @override
  String splitQuickYouOwe(String amount) {
    return 'You owe $amount';
  }

  @override
  String get splitWhoPaid => 'Who paid?';

  @override
  String get splitTabEqualShort => 'Equal';

  @override
  String get splitTabExactShort => 'Exact ₹';

  @override
  String get splitTabPercentShort => 'Percent';

  @override
  String get splitTabAdjustShort => 'Adjust';

  @override
  String splitAddsUp(String amount) {
    return 'Adds up to $amount';
  }

  @override
  String splitLockRow(String name) {
    return 'Lock $name\'s amount';
  }

  @override
  String splitUnlockRow(String name) {
    return 'Unlock $name\'s amount';
  }

  @override
  String get splitMoreWays => 'More ways';

  @override
  String get splitEditTitle => 'Edit split';

  @override
  String get splitDateLabel => 'Date';

  @override
  String get splitDateToday => 'Today';

  @override
  String get splitDatePaidMark => 'the day you paid';

  @override
  String get splitDateYesterday => 'Yesterday';

  @override
  String splitDateDay(int day, String month) {
    return '$day $month';
  }

  @override
  String splitDateDayYear(int day, String month, int year) {
    return '$day $month $year';
  }

  @override
  String get splitAddNote => 'Add note';

  @override
  String get splitPayerNotOnFincy =>
      'People need to join Fincy before you can split with them.';

  @override
  String splitShareCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shares',
      one: '1 share',
    );
    return '$_temp0';
  }

  @override
  String get splitPadTyped => 'You typed this';

  @override
  String get splitPadShares => 'Shares the rest';

  @override
  String get splitPadHint => 'Tap an amount to work it out on the calculator.';

  @override
  String get splitPadClear => 'Clear typed';

  @override
  String get splitPadRest => 'Share the rest';

  @override
  String get splitPadNext => 'Next person';

  @override
  String get splitPadMore => 'More than a share';

  @override
  String get splitPadLess => 'Less than a share';

  @override
  String get splitsShares => 'Shares';

  @override
  String get splitsViewSplit => 'View split';

  @override
  String get splitsSavedTitle => 'Split saved';

  @override
  String get splitWhoIsIn => 'Who is in?';

  @override
  String get splitChangeAmount => 'Change';

  @override
  String get splitWhoGroup => 'Group';

  @override
  String get splitsPhotoTitle => 'Bill';

  @override
  String get splitsPhotoFirst => 'First photo';

  @override
  String get splitsPhotoShown => 'Shown on the split';

  @override
  String get splitsPhotoMakeFirst => 'Make first';

  @override
  String get settleNotLinked =>
      'Your earlier try was saved, but the payments were not linked to it. Open the settle-up to link them.';

  @override
  String get settleLinkPayments => 'Link a payment';

  @override
  String get settleChangePayments => 'Change payments';

  @override
  String get groupSettingsSave => 'Save';

  @override
  String get settleSeveral => 'Paid with several payments or cash';

  @override
  String get splitDone => 'Done';

  @override
  String get splitPayerYou => 'you';

  @override
  String splitAmountTitle(String amount) {
    return 'Split $amount';
  }

  @override
  String splitDeleteRowTitle(String note, String amount) {
    return 'Delete \"$note\" $amount?';
  }

  @override
  String splitRowMenuTitle(String note, String amount) {
    return '$note · $amount';
  }

  @override
  String get splitDeleteLocalMessage => 'It is removed from this phone only.';

  @override
  String get splitDeleteFailed => 'Could not delete that split. Try again.';

  @override
  String splitPopupTitle(String amount, String payee) {
    return 'Split $amount · $payee';
  }

  @override
  String get splitEditAmount => 'Edit amount';

  @override
  String splitEachLine(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0 · $amount each';
  }

  @override
  String splitEachAboutLine(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0 · about $amount each';
  }

  @override
  String splitGetBackLine(String amount) {
    return 'You get back $amount';
  }

  @override
  String splitOweLine(String amount) {
    return 'You owe $amount';
  }

  @override
  String get splitNotInSplitLine => 'You\'re not in this split';

  @override
  String get splitPeopleChanged => 'People changed. Check and save again.';

  @override
  String get splitPickGroupToSkipYou =>
      'Pick a group to add a split you\'re not part of';

  @override
  String get splitsClose => 'Close';

  @override
  String get swipeSplitLabel => 'Split';

  @override
  String txnRowOfPaid(String paid) {
    return 'of $paid';
  }

  @override
  String txnYourShare(String share, String paid) {
    return 'Your share $share of $paid';
  }

  @override
  String txnPartShare(String counted, String paid, String share) {
    return 'Counts as $counted of $paid, your share $share';
  }

  @override
  String txnShareWithGroup(String line, String group) {
    return '$line · $group';
  }

  @override
  String get splitsGroupSettings => 'Group settings';

  @override
  String get splitsGroupPhotoLabel => 'Group photo';

  @override
  String get splitsRemovePhoto => 'Remove photo';

  @override
  String splitsRemoveMember(String name) {
    return 'Remove $name';
  }

  @override
  String splitsRemoveMemberTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String splitsRemoveMemberMessage(String name) {
    return '$name will no longer be in this group.';
  }

  @override
  String get splitsRemoveConfirm => 'Remove';

  @override
  String splitsMemberUnsettled(String name) {
    return '$name has an unsettled balance in this group. Settle up first.';
  }

  @override
  String get splitsPendingInvites => 'Invited';

  @override
  String get splitsCancelInvite => 'Cancel invite';

  @override
  String get splitsLeaveGroup => 'Leave group';

  @override
  String splitsLeaveTitle(String group) {
    return 'Leave $group?';
  }

  @override
  String get splitsLeaveMessage =>
      'You will no longer see this group or its expenses.';

  @override
  String get splitsLeaveConfirm => 'Leave';

  @override
  String get splitsDeleteGroup => 'Delete group';

  @override
  String splitsDeleteGroupTitle(String group) {
    return 'Delete $group?';
  }

  @override
  String get splitsDeleteGroupMessage =>
      'The group and all its expenses are deleted for everyone. This cannot be undone.';

  @override
  String get splitsDeleteConfirm => 'Delete';

  @override
  String get splitsGroupNotSettled =>
      'Everyone must be settled up before the group can be deleted.';

  @override
  String get splitsSomeone => 'Someone';

  @override
  String splitsDetailPaidBy(String name) {
    return 'Paid by $name';
  }

  @override
  String splitsDetailAddedBy(String name, String date) {
    return 'Added by $name · $date';
  }

  @override
  String splitsDetailEditedBy(String name) {
    return 'Edited by $name';
  }

  @override
  String splitsDetailDeletedBy(String name) {
    return 'Deleted by $name';
  }

  @override
  String get splitsDetailEdit => 'Edit';

  @override
  String get splitsDetailDelete => 'Delete';

  @override
  String get splitsDetailDeleteTitle => 'Delete this split?';

  @override
  String get splitsDetailDeleteMessage => 'It is removed for everyone in it.';

  @override
  String get splitsDetailTotal => 'Total';

  @override
  String splitsDetailPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get splitsDetailShare => 'Share';

  @override
  String splitsShareHeader(
    String title,
    String total,
    String payer,
    String date,
  ) {
    return '$title, $total. Paid by $payer on $date.';
  }

  @override
  String splitsShareLine(String name, String amount) {
    return '$name: $amount';
  }

  @override
  String get splitsShareMe => 'Me';

  @override
  String get splitsShareMePayer => 'me';

  @override
  String get splitsLeaveUnsettled =>
      'You have an unsettled balance in this group. Settle up first.';

  @override
  String get splitsPhotoTake => 'Take photo';

  @override
  String get splitsPhotoGallery => 'Choose from gallery';

  @override
  String get splitsPhotoAdd => 'Add photo';

  @override
  String get splitsPhotoRemove => 'Remove photo';

  @override
  String get splitsPhotoRetry => 'Retry upload';

  @override
  String get splitsPhotoUploading => 'Uploading photo';

  @override
  String get splitsPhotoFailed => 'A photo didn\'t upload. Retry or remove it.';

  @override
  String get splitsPhotoPickFailed => 'Could not open that photo.';

  @override
  String get splitsPhotoUploadFailed =>
      'Could not upload that photo. Try again.';

  @override
  String get splitsPhotoOpen => 'Open photo';

  @override
  String get splitsPhotoClose => 'Close photo';

  @override
  String get splitsGroupPhotoAdd => 'Add photo';

  @override
  String get splitsGroupPhotoChange => 'Change photo';

  @override
  String get addPersonTitle => 'Add someone';

  @override
  String get addPersonSearch => 'Search people';

  @override
  String get addPersonContacts => 'Pick from contacts';

  @override
  String get addPersonType => 'Type a number';

  @override
  String get addPersonNote =>
      'Fincy checks the number you pick to see if they\'re on Fincy. Numbers of people not on Fincy stay on your phone.';

  @override
  String get addPersonNumberChoose => 'Which number?';

  @override
  String get addPersonCheck => 'Check number';

  @override
  String get addPersonNoPeople => 'No one matches.';

  @override
  String get addPersonLookupFailed => 'Could not check that number. Try again.';

  @override
  String get addPersonPickFailed =>
      'Could not open your contacts. Type the number instead.';

  @override
  String get addPersonNoNumber =>
      'That contact has no phone number. Type it instead.';

  @override
  String addPersonInvited(String name) {
    return 'Invite sent to $name. They\'ll join once they accept.';
  }

  @override
  String addPersonRequested(String name) {
    return 'Request sent to $name. You can split once they accept.';
  }

  @override
  String get addPersonInvitedWaiting => 'Invited, waiting';

  @override
  String addPersonDeclined(String name) {
    return 'You can invite $name again 24 hours after the last invite was declined or cancelled.';
  }

  @override
  String addPersonAlreadyMember(String name) {
    return '$name is already in this group.';
  }

  @override
  String addPersonConnected(String name) {
    return 'You and $name are already connected.';
  }

  @override
  String get addPersonYourself => 'That is your own number.';

  @override
  String get inviteToFincyTitle => 'Invite to Fincy';

  @override
  String inviteToFincyMessage(String name, String me, String link) {
    return 'Hi $name! $me uses Fincy to split bills and track spending. Join me on Fincy: $link';
  }

  @override
  String get inviteViaSms => 'SMS';

  @override
  String get inviteViaWhatsApp => 'WhatsApp';

  @override
  String get inviteViaEmail => 'Email';

  @override
  String get inviteViaCopy => 'Copy';

  @override
  String get inviteMoreWays => 'More ways';

  @override
  String inviteName(String name) {
    return 'Invite $name';
  }

  @override
  String get inviteMessageLabel => 'Message';

  @override
  String get inviteCopyMessage => 'Copy message';

  @override
  String get inviteMessageCopied => 'Message copied';

  @override
  String get inviteOpenFailed => 'Could not open that app.';

  @override
  String splitNeedsJoin(String name) {
    return '$name needs to join Fincy first. Invite them.';
  }

  @override
  String get splitNeedsJoinAction => 'Invite';

  @override
  String invitesAddedYou(String inviter, String group) {
    return '$inviter invited you to $group';
  }

  @override
  String invitesWantsToSplit(String inviter) {
    return '$inviter wants to split with you';
  }

  @override
  String get invitesAccept => 'Accept';

  @override
  String get invitesReject => 'Reject';

  @override
  String get invitesGroupFull =>
      'This group is full. Ask someone in it to make room.';

  @override
  String get invitesFailed => 'Could not answer the invite. Try again.';

  @override
  String homeInvitesBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count split invites',
      one: '1 split invite',
    );
    return '$_temp0';
  }

  @override
  String get splitsAddPeople => 'Add people';

  @override
  String get splitsPersonSplitsHeader => 'Splits';

  @override
  String get inviteSenderFallback => 'A friend';

  @override
  String get splitStepWho => 'Who';

  @override
  String get splitStepHow => 'How';

  @override
  String get splitStepDetails => 'Details';

  @override
  String get splitStepBack => 'Previous step';

  @override
  String get splitsNext => 'Next';

  @override
  String get splitSearchGroups => 'Search groups';

  @override
  String get splitSearchPeople => 'Search people';

  @override
  String get splitSearchNoMatch => 'No match';

  @override
  String get splitStepPayment => 'Payment';

  @override
  String get splitPaySearch => 'Search payments';

  @override
  String get splitPayRecent => 'Recent payments';

  @override
  String get splitPayNone => 'No recent payments to split.';

  @override
  String get splitPayEnterAmount => 'Enter an amount instead';

  @override
  String get splitPayPick => 'Pick a payment instead';

  @override
  String get splitsWhosIn => 'Who\'s in?';

  @override
  String splitsPickedCount(int count) {
    return '$count picked';
  }

  @override
  String get splitsOnFincy => 'On Fincy';

  @override
  String get splitsContactsTile => 'Contacts';

  @override
  String get splitsNumberTile => 'Number';

  @override
  String splitsGroupCreateInvite(int count) {
    return 'Create and invite $count';
  }

  @override
  String splitsGroupBorrowed(String amount) {
    return 'you borrowed $amount';
  }

  @override
  String splitsGroupLent(String amount) {
    return 'you lent $amount';
  }

  @override
  String get splitsGroupSettlePick => 'Settle up with';

  @override
  String splitsPersonOwesYou(String name) {
    return '$name owes you';
  }

  @override
  String splitsPersonYouOwe(String name) {
    return 'You owe $name';
  }

  @override
  String splitsWithName(String name) {
    return 'Splits with $name';
  }

  @override
  String splitsTagDate(String tag, String date) {
    return '$tag · $date';
  }

  @override
  String settleTheyPaidYou(String name) {
    return '$name paid you';
  }

  @override
  String settleYouPaidThem(String name) {
    return 'You paid $name';
  }

  @override
  String settleOwesSettles(String name, String amount) {
    return '$name owes $amount. This settles it.';
  }

  @override
  String settleYouOweSettles(String amount) {
    return 'You owe $amount. This settles it.';
  }

  @override
  String settleStaysOpen(String due, String rest) {
    return 'Out of $due. $rest stays open.';
  }

  @override
  String settleOverDue(String extra, String due) {
    return '$extra more than the $due due. You will be asked about it.';
  }

  @override
  String get settleHowReceived => 'How did it reach you?';

  @override
  String get settleHowPaid => 'How did you pay?';

  @override
  String settleHowFrom(String amount, String name) {
    return '$amount from $name';
  }

  @override
  String settleHowTo(String amount, String name) {
    return '$amount to $name';
  }

  @override
  String get settleCash => 'Cash';

  @override
  String get settleCashSub => 'Just write it down';

  @override
  String get settleByBank => 'UPI or bank';

  @override
  String get settleByBankSub => 'Pick it from your payments';

  @override
  String get settleMix => 'A mix';

  @override
  String get settleMixSub => 'Part UPI, part cash, or several payments';

  @override
  String get settleCashPart => 'Cash';

  @override
  String get settleUpiPart => 'UPI, added by hand';

  @override
  String get settleBankPart => 'Bank transfer, added by hand';

  @override
  String get settleCashSubPart => 'Not from your payments';

  @override
  String get settleHandSubPart => 'Written down only';

  @override
  String settlePartOf(String amount) {
    return 'Part of $amount';
  }

  @override
  String get settlePartAll => 'All of this payment';

  @override
  String settlePartUsed(String amount, String used) {
    return 'Of $amount · $used used';
  }

  @override
  String settleLeftToUse(String amount) {
    return '$amount left to use';
  }

  @override
  String settleChangeAmount(String amount) {
    return 'Change amount, $amount';
  }

  @override
  String get settleRemovePart => 'Remove this part';

  @override
  String get settlePartRemoved => 'Part removed';

  @override
  String get settleUndo => 'Undo';

  @override
  String get settleAddCash => 'Add cash';

  @override
  String get settleAddPayment => 'Add payment';

  @override
  String get settleAddOther => 'Not in Fincy yet?';

  @override
  String get settleAddOtherSub => 'Add it by hand, or as cash';

  @override
  String get settleOtherTitle => 'What was it?';

  @override
  String get settleOtherNote => 'Fincy only writes it down. No money moves.';

  @override
  String get settleUpiName => 'UPI';

  @override
  String get settleBankName => 'Bank transfer';

  @override
  String settleRestAsCash(String amount) {
    return 'Add $amount as cash';
  }

  @override
  String settleInParts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count parts',
      one: 'in 1 part',
    );
    return '$_temp0';
  }

  @override
  String settleDue(String amount) {
    return '$amount due';
  }

  @override
  String get settleNothingAdded => 'Nothing added yet. Add how it was paid.';

  @override
  String settleMoreThanOwedThem(String extra, String name) {
    return '$extra more than $name owes. Next asks what it was.';
  }

  @override
  String settleMoreThanOwedYou(String extra) {
    return '$extra more than you owe. Next asks what it was.';
  }

  @override
  String settleNotCovered(String short, String target, String sum) {
    return '$short of $target is not covered. Add a part, or record only $sum.';
  }

  @override
  String get settleExactly => 'This settles it exactly.';

  @override
  String settleAfter(String state) {
    return '$state after this.';
  }

  @override
  String get settleAllSquare => 'All square';

  @override
  String settleTheyStillOwe(String name, String amount) {
    return '$name still owes you $amount';
  }

  @override
  String settleYouStillOwe(String name, String amount) {
    return 'You still owe $name $amount';
  }

  @override
  String settleTheyNowOwe(String name, String amount) {
    return '$name now owes you $amount';
  }

  @override
  String settleYouNowOwe(String name, String amount) {
    return 'You now owe $name $amount';
  }

  @override
  String get settlePartTitle => 'How much of it?';

  @override
  String get settleCashTitle => 'How much cash?';

  @override
  String settleHandTitle(String via) {
    return 'How much by $via?';
  }

  @override
  String settleTheRest(String amount) {
    return 'The rest, $amount';
  }

  @override
  String settleAllOf(String amount) {
    return 'All, $amount';
  }

  @override
  String settleNotUsed(String amount) {
    return '$amount of it is not used here.';
  }

  @override
  String get settleSave => 'Save';

  @override
  String get settleExtraTitle => 'The extra';

  @override
  String settleExtraThem(String extra, String name) {
    return '$extra more than $name owed. What was it?';
  }

  @override
  String settleExtraYou(String extra) {
    return '$extra more than you owed. What was it?';
  }

  @override
  String get settleCarrySub =>
      'Record all of it and carry the extra on the balance';

  @override
  String settleTrim(String amount) {
    return 'Count only $amount';
  }

  @override
  String get settleTrimSub => 'The extra stays outside this settle-up';

  @override
  String get settleElse => 'It was for something else';

  @override
  String settleElseSub(String amount) {
    return 'Count $amount and note what the rest was';
  }

  @override
  String get settleElseField => 'What was it for?';

  @override
  String get settleConfirmTitle => 'Check and record';

  @override
  String get settleAfterThis => 'After this';

  @override
  String get settleWhen => 'When';

  @override
  String get settleRecordsOnly => 'Fincy only records this. No money moves.';

  @override
  String settleRecord(String amount) {
    return 'Record $amount';
  }

  @override
  String get settleNext => 'Next';

  @override
  String settleRestNote(String amount, String why) {
    return 'The other $amount was for: $why';
  }

  @override
  String settleOutside(String amount) {
    return 'The other $amount is not part of this.';
  }

  @override
  String settleCashNote(String amount) {
    return 'Cash $amount';
  }

  @override
  String settleUpiNote(String amount) {
    return 'UPI added by hand $amount';
  }

  @override
  String settleBankNote(String amount) {
    return 'Bank transfer added by hand $amount';
  }

  @override
  String settledWith(String name) {
    return 'Settled with $name';
  }

  @override
  String get settleUndone => 'Settle-up removed. Nothing is recorded.';

  @override
  String get settleUndoFailed =>
      'Could not undo this. Delete it from the history.';

  @override
  String get settlePickedSuggestExact => 'Exact match';

  @override
  String get settlePickedSuggestName => 'Same name';

  @override
  String settleReceivedIn(String month) {
    return 'Received in $month';
  }

  @override
  String settleSentIn(String month) {
    return 'Sent in $month';
  }

  @override
  String get settleHeroCount => 'Payments';

  @override
  String get settleHeroFree => 'Free to use';

  @override
  String get settleDates => 'Dates';

  @override
  String get settleFilter => 'Category';

  @override
  String get settleAnyCategory => 'Any category';

  @override
  String get settleChosen => 'chosen';

  @override
  String settleToCover(String amount) {
    return '$amount to cover';
  }

  @override
  String get settleTickHint => 'Tick one or more payments.';

  @override
  String settleShort(String amount) {
    return '$amount short. Add the rest next.';
  }

  @override
  String settleOver(String amount) {
    return '$amount more than needed. Next, use only part.';
  }

  @override
  String get settleCovers => 'Covers it exactly.';

  @override
  String settleOtherParts(String amount) {
    return '$amount is already added in other parts.';
  }

  @override
  String get settleChoosePayment => 'Choose a payment';

  @override
  String get settleBackToParts => 'Back to the parts';

  @override
  String settleUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use $count payments',
      one: 'Use this payment',
    );
    return '$_temp0';
  }

  @override
  String get settleRecordedBy => 'Recorded by';

  @override
  String get settleDelete => 'Delete settle-up';

  @override
  String get settleLinkedNote =>
      'Which payments you linked stays on this phone. The part used here does not count as income.';

  @override
  String splitGroupPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get splitsPhotoRemoved => 'Photo removed';

  @override
  String splitsPhotoUpTo(int max) {
    return 'Up to $max';
  }

  @override
  String splitsPhotoCount(int count, int max) {
    return '$count of $max added';
  }

  @override
  String splitsPhotoPosition(int index, int total) {
    return '$index of $total';
  }

  @override
  String get splitsPhotoPrevious => 'Photo before';

  @override
  String get splitsPhotoNext => 'Next photo';

  @override
  String settleRowTitle(String amount, String date) {
    return 'Settled $amount · $date';
  }

  @override
  String settleRowPaid(String name) {
    return 'You paid $name';
  }

  @override
  String settleRowReceived(String name) {
    return '$name paid you';
  }

  @override
  String get settleDetailTitle => 'Settle-up';

  @override
  String get settleLinkedPayment => 'Linked payment';

  @override
  String settleUsed(String amount) {
    return '$amount used';
  }

  @override
  String get settleNote => 'Note';

  @override
  String get settleDeleteTitle => 'Delete this settle-up?';

  @override
  String get settleDeleteMessage =>
      'It is removed for both of you and the balance changes back. A linked payment counts in full again.';

  @override
  String get settleDeleteAllMessage =>
      'This removes the whole settle-up, in every group it covered, for both of you. The balances change back.';

  @override
  String get settleCancelledOut => 'Balances cancelled out';

  @override
  String get settleDeleteFailed => 'Could not delete this. Try again.';

  @override
  String get settlePickTitle => 'Pick a payment';

  @override
  String get settleSuggested => 'Suggested';

  @override
  String get settleSearchPayments => 'Search all payments';

  @override
  String get settleNoPayments =>
      'No recent payments. Add it by hand, or as cash.';

  @override
  String get settleNoMatch => 'No payment matches.';

  @override
  String settleRowFromTo(String from, String to) {
    return '$from paid $to';
  }

  @override
  String txnSettleUp(String amount) {
    return 'Settle-up $amount';
  }

  @override
  String get settleOpenFailed => 'Could not open this settle-up. Try again.';

  @override
  String get settleLinkCleared =>
      'That settle-up was removed. The payment counts in full again.';

  @override
  String get settleLinkMissingTitle => 'Settle-up not found';

  @override
  String get settleLinkMissingMessage =>
      'This settle-up is no longer there. Remove the link so the payment counts in full again.';

  @override
  String get settleRemoveLink => 'Remove link';

  @override
  String get splitPayModePick => 'Pick a payment';

  @override
  String get splitPayModeEnter => 'Enter amount';

  @override
  String get splitsLeftGroup => 'Left group';

  @override
  String splitsRemovePerson(String name) {
    return 'Remove $name';
  }

  @override
  String splitsRemovePersonTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String splitsRemovePersonMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Their $count entries on this phone are deleted. This can\'t be undone.',
      one: 'Their 1 entry on this phone is deleted. This can\'t be undone.',
      zero:
          'Nothing else is kept for them on this phone. This can\'t be undone.',
    );
    return '$_temp0';
  }

  @override
  String get splitsRemovePersonConfirm => 'Remove';

  @override
  String balanceGapReceived(String amount, String bank, String account) {
    return '$amount more in $bank ••$account than Fincy saw. Money received?';
  }

  @override
  String balanceGapSpent(String amount, String bank, String account) {
    return '$amount less in $bank ••$account than Fincy saw. Money spent?';
  }

  @override
  String balanceGapWindow(String from, String to) {
    return 'Between $from and $to';
  }

  @override
  String get balanceGapAdd => 'Add it';

  @override
  String get balanceGapNotNow => 'Not now';

  @override
  String get balanceChecksTitle => 'Balance checks';

  @override
  String get balanceChecksImport => 'Import statement';

  @override
  String get balanceChecksEmptyTitle => 'Nothing to check';

  @override
  String get balanceChecksEmpty => 'Fincy has no new balance gaps to show.';

  @override
  String get settingsStatement => 'Import statement';

  @override
  String get statementImportTitle => 'Import statement';

  @override
  String get statementImportPick => 'Choose PDF';

  @override
  String get statementImportReading => 'Reading your statement…';

  @override
  String get statementImportScanTitle => 'This PDF is a scan';

  @override
  String get statementImportScan =>
      'Fincy can read only statements downloaded from your bank.';

  @override
  String get statementImportUnreadableTitle =>
      'Fincy couldn\'t read this statement';

  @override
  String get statementImportUnreadable =>
      'Try a statement PDF downloaded from your bank\'s app or website.';

  @override
  String get statementImportTryAgain => 'Choose another PDF';

  @override
  String get statementPasswordTitle => 'This statement has a password';

  @override
  String get statementPasswordBody =>
      'Banks often use your birth date or customer number. It is used once and not kept.';

  @override
  String get statementPasswordWrong => 'That password did not work. Try again.';

  @override
  String get statementPasswordHint => 'Password';

  @override
  String get statementPasswordOpen => 'Open statement';

  @override
  String get statementBankChoose => 'Choose your bank';

  @override
  String get statementBankSheetTitle => 'Which bank?';

  @override
  String get statementAccountHint => 'Last 4 digits of the account';

  @override
  String get statementAccountLabel => 'Account ending';

  @override
  String statementPeriod(String from, String to) {
    return '$from to $to';
  }

  @override
  String statementUnreadableRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows couldn\'t be read',
      one: '1 row couldn\'t be read',
    );
    return '$_temp0';
  }

  @override
  String get statementNothingNew =>
      'Everything in this statement is already in Fincy.';

  @override
  String statementAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count payments',
      one: 'Add 1 payment',
    );
    return '$_temp0';
  }

  @override
  String statementAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count payments from your statement',
      one: 'Added 1 payment from your statement',
    );
    return '$_temp0';
  }

  @override
  String get statementImporting => 'Adding payments…';

  @override
  String get statementSettingsBody =>
      'Add the payments Fincy missed from a bank statement PDF. Fincy reads it on this phone and keeps nothing of the file.';

  @override
  String get statementImportFailed => 'Couldn\'t add the payments. Try again.';

  @override
  String get statementPreviewFailed =>
      'Couldn\'t check this statement. Try again.';

  @override
  String get txnEditEntry => 'Edit name and note';

  @override
  String get txnDeleteEntry => 'Delete entry';

  @override
  String get txnDeleteEntryTitle => 'Delete this entry?';

  @override
  String get txnDeleteEntryMessage =>
      'It is removed from every screen and total.';

  @override
  String get txnDeleteEntryWithCopiesMessage =>
      'It and the copies linked to it are removed from every screen and total.';

  @override
  String get txnDeleteEntryConfirm => 'Delete';

  @override
  String get txnEntryDeleted => 'Entry deleted';

  @override
  String get txnDeleteSplitFirstTitle => 'Delete its split first';

  @override
  String get txnDeleteSplitFirstMessage =>
      'This entry has a split. Delete the split, then delete the entry.';

  @override
  String get txnOpenSplit => 'Open split';

  @override
  String budgetSuggestTitle(String amount) {
    return 'Suggested: $amount a month';
  }

  @override
  String budgetSuggestBasis(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'Based on your last $months months',
      one: 'Based on 1 month of your spending',
    );
    return '$_temp0';
  }

  @override
  String get budgetSuggestSet => 'Set this budget';

  @override
  String get budgetSuggestOther => 'Choose another amount';

  @override
  String get importNoneTitle => 'No bank payments found';

  @override
  String get importNoneBody =>
      'Fincy did not find any bank payment messages it can read on this phone.';

  @override
  String get importNoneGmail => 'Link Gmail';

  @override
  String get importNoneBank => 'Ask for your bank';

  @override
  String importUnreadLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count senders could not be read. Ask for your bank',
      one: '1 sender could not be read. Ask for your bank',
    );
    return '$_temp0';
  }

  @override
  String get txnSamePayment => 'Same as another payment';

  @override
  String get txnNotSamePayment => 'Not the same payment';

  @override
  String get samePaymentTitle => 'Which one is the same payment?';

  @override
  String get samePaymentNone =>
      'No other payment of this amount within 7 days.';

  @override
  String get samePaymentPick => 'Link as the same payment';

  @override
  String get samePaymentLinked => 'Linked. Counted once.';

  @override
  String get samePaymentUnlinked => 'They are separate payments again.';

  @override
  String get samePaymentBothTied =>
      'Both have a split, settle-up or linked group. Remove one first.';

  @override
  String categoryWithSubcategory(String category, String subcategory) {
    return '$category · $subcategory';
  }

  @override
  String get subcategoryNotSet => 'Not set';

  @override
  String subcategoryJust(String category) {
    return 'Just $category';
  }

  @override
  String get subcategoryAdd => '+ Add';

  @override
  String get subcategoryAddAction => 'Add subcategory';

  @override
  String get subcategoryNewTitle => 'New subcategory';

  @override
  String get subcategoryEditTitle => 'Rename subcategory';

  @override
  String subcategoryListTooltip(String name) {
    return 'Subcategories of $name';
  }

  @override
  String get subcategoryEmpty => 'No subcategories yet.';

  @override
  String subcategoryDeleteMessage(String category) {
    return 'Its payments and rules stay in $category.';
  }

  @override
  String get subcategoryDeleteAction => 'Delete';

  @override
  String get subFoodDelivery => 'Delivery';

  @override
  String get subFoodRestaurant => 'Restaurant';

  @override
  String get subFoodCafe => 'Cafe';

  @override
  String get subFoodSnacks => 'Snacks & sweets';

  @override
  String get subGroceriesQuickDelivery => 'Quick delivery';

  @override
  String get subGroceriesFruitVeg => 'Fruit & vegetables';

  @override
  String get subGroceriesDairy => 'Milk & dairy';

  @override
  String get subGroceriesMeatFish => 'Meat & fish';

  @override
  String get subTransportAuto => 'Auto';

  @override
  String get subTransportCab => 'Cab';

  @override
  String get subTransportBikeTaxi => 'Bike taxi';

  @override
  String get subTransportMetro => 'Metro';

  @override
  String get subTransportBus => 'Bus';

  @override
  String get subTransportTrain => 'Train';

  @override
  String get subTransportParkingToll => 'Parking & toll';

  @override
  String get subTransportRental => 'Rental';

  @override
  String get subFuelPetrol => 'Petrol';

  @override
  String get subFuelDiesel => 'Diesel';

  @override
  String get subFuelCng => 'CNG';

  @override
  String get subFuelEvCharging => 'EV charging';

  @override
  String get subShoppingClothes => 'Clothes & shoes';

  @override
  String get subShoppingElectronics => 'Electronics';

  @override
  String get subShoppingHome => 'Home';

  @override
  String get subShoppingJewellery => 'Jewellery';

  @override
  String get subShoppingOnline => 'Online';

  @override
  String get subRentHouse => 'House rent';

  @override
  String get subRentPgHostel => 'PG & hostel';

  @override
  String get subRentMaintenance => 'Maintenance';

  @override
  String get subRentDeposit => 'Deposit';

  @override
  String get subUtilitiesElectricity => 'Electricity';

  @override
  String get subUtilitiesWater => 'Water';

  @override
  String get subUtilitiesGas => 'Gas';

  @override
  String get subSubscriptionsVideo => 'Video';

  @override
  String get subSubscriptionsMusic => 'Music';

  @override
  String get subSubscriptionsApps => 'Apps & software';

  @override
  String get subSubscriptionsNews => 'News & reading';

  @override
  String get subEntertainmentMovies => 'Movies';

  @override
  String get subEntertainmentGames => 'Games';

  @override
  String get subEntertainmentEvents => 'Events';

  @override
  String get subEntertainmentOutings => 'Outings';

  @override
  String get subTravelFlights => 'Flights';

  @override
  String get subTravelHotels => 'Hotels';

  @override
  String get subTravelTrain => 'Train';

  @override
  String get subTravelBus => 'Bus';

  @override
  String get subTravelTours => 'Tours';

  @override
  String get subHealthDoctor => 'Doctor';

  @override
  String get subHealthMedicine => 'Medicine';

  @override
  String get subHealthTests => 'Tests';

  @override
  String get subHealthHospital => 'Hospital';

  @override
  String get subInvestmentsMutualFunds => 'Mutual funds';

  @override
  String get subInvestmentsStocks => 'Stocks';

  @override
  String get subInvestmentsGold => 'Gold';

  @override
  String get subInvestmentsDeposits => 'Deposits';

  @override
  String get subPhoneInternetMobile => 'Mobile';

  @override
  String get subPhoneInternetBroadband => 'Broadband';

  @override
  String get subPhoneInternetTv => 'TV & DTH';

  @override
  String get subEducationFees => 'Fees';

  @override
  String get subEducationCourses => 'Courses';

  @override
  String get subEducationBooks => 'Books';

  @override
  String get subPersonalCareSalon => 'Salon';

  @override
  String get subPersonalCareSpa => 'Spa';

  @override
  String get subPersonalCareCosmetics => 'Cosmetics';

  @override
  String get subFitnessGym => 'Gym';

  @override
  String get subFitnessSports => 'Sports';

  @override
  String get subFitnessYoga => 'Yoga';

  @override
  String get subHomeCareRepairs => 'Repairs';

  @override
  String get subHomeCareFurniture => 'Furniture';

  @override
  String get subHomeCareAppliances => 'Appliances';

  @override
  String get subHouseholdHelpMaid => 'Maid';

  @override
  String get subHouseholdHelpCook => 'Cook';

  @override
  String get subHouseholdHelpLaundry => 'Laundry';

  @override
  String get subVehicleService => 'Service';

  @override
  String get subVehicleWash => 'Wash';

  @override
  String get subVehicleParts => 'Parts';

  @override
  String get subKidsSchool => 'School';

  @override
  String get subKidsToys => 'Toys';

  @override
  String get subKidsChildcare => 'Childcare';

  @override
  String get subPetsFood => 'Food';

  @override
  String get subPetsVet => 'Vet';

  @override
  String get subPetsGrooming => 'Grooming';

  @override
  String get subInsuranceHealth => 'Health';

  @override
  String get subInsuranceLife => 'Life';

  @override
  String get subInsuranceVehicle => 'Vehicle';

  @override
  String get subLoanEmiHome => 'Home loan';

  @override
  String get subLoanEmiVehicle => 'Vehicle loan';

  @override
  String get subLoanEmiPersonal => 'Personal loan';

  @override
  String get subLoanEmiCard => 'Card EMI';

  @override
  String get subTaxesFeesIncomeTax => 'Income tax';

  @override
  String get subTaxesFeesBankCharges => 'Bank charges';

  @override
  String get subTaxesFeesFines => 'Fines';

  @override
  String get calcTitle => 'Calculator';

  @override
  String get calcDelete => 'Delete';

  @override
  String get calcDivide => 'Divide';

  @override
  String get calcMultiply => 'Multiply';

  @override
  String get calcSubtract => 'Subtract';

  @override
  String get calcAdd => 'Add';

  @override
  String get calcDone => 'Done';

  @override
  String get calcDivideByZero => 'You cannot divide by zero.';

  @override
  String get calcNotPositive => 'The total must be more than zero.';

  @override
  String calcAboveMax(String amount) {
    return 'The total cannot be more than $amount.';
  }

  @override
  String get datePickTitle => 'Pick a date';

  @override
  String get dateRangeTitle => 'Pick dates';

  @override
  String get datePrevMonth => 'Month before';

  @override
  String get dateNextMonth => 'Month after';

  @override
  String get datePrevYear => 'Year before';

  @override
  String get dateNextYear => 'Year after';

  @override
  String get dateChooseMonth => 'Choose month and year';

  @override
  String get dateBackToDays => 'Back to the days';

  @override
  String get dateClose => 'Close';

  @override
  String get dateDone => 'Done';

  @override
  String dateSpan(String from, String to) {
    return '$from to $to';
  }

  @override
  String dateSpanOpen(String from) {
    return '$from to …';
  }

  @override
  String get dateLast7 => 'Last 7 days';

  @override
  String get dateThisMonth => 'This month';

  @override
  String get dateLastMonth => 'Last month';

  @override
  String dateMarked(String day, String label) {
    return '$day, $label';
  }

  @override
  String chartPoint(String label, String value) {
    return '$label, $value';
  }

  @override
  String meterPercent(int percent) {
    return '$percent percent';
  }

  @override
  String get controlOn => 'On';

  @override
  String get controlOff => 'Off';

  @override
  String get searchClear => 'Clear search';

  @override
  String stepNumeralOf(int total) {
    return 'of $total';
  }

  @override
  String stepNumeralLabel(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get insightsOpenCalendar => 'Open the calendar';

  @override
  String insightsWaveLabel(String month) {
    return 'Spending in $month, day by day';
  }

  @override
  String insightsWaveDay(String date, String amount) {
    return '$date, $amount';
  }

  @override
  String get insightsWaveToday => 'Today';

  @override
  String get insightsWaveDaySee => 'See that day';

  @override
  String get insightsLookCloser => 'Look closer';

  @override
  String get insightsSaveToKeep => 'a month to keep';

  @override
  String insightsSaveChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return '$_temp0';
  }

  @override
  String insightsCompareLess(String month) {
    return 'less than $month';
  }

  @override
  String insightsCompareMore(String month) {
    return 'more than $month';
  }

  @override
  String insightsCompareSameAs(String month) {
    return 'the same as $month';
  }

  @override
  String get insightsHabitsTopDay => 'cost the most';

  @override
  String get insightsTrendsUsual => 'a usual month';

  @override
  String get insightsTrendsSoon => 'Your months fill in here';

  @override
  String get insightsTrendsPremium => 'A year of spending, on Premium';

  @override
  String get insightsWhereItWent => 'Where it went';

  @override
  String insightsChangeOn(String change, String month) {
    return '$change on $month';
  }

  @override
  String insightsSameAs(String month) {
    return 'same as $month';
  }

  @override
  String get insightsAllPayments => 'All payments';

  @override
  String get insightsAlso => 'Also';

  @override
  String get insightsPatternsRow => 'Patterns';

  @override
  String insightsPatternsNeedOk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count need your OK',
      one: '1 needs your OK',
    );
    return '$_temp0';
  }

  @override
  String get insightsPatternsSub => 'Habits Fincy noticed';

  @override
  String get insightsYearSub => 'Days under budget, month by month';

  @override
  String get insightsMilestonesSub => 'What you have reached';

  @override
  String get insightsStillWithYou => 'Still with you';

  @override
  String get insightsOverIncome => 'Spent over what came in';

  @override
  String insightsKept(int percent, String amount, String month) {
    return 'You kept $percent% of the $amount that came in in $month.';
  }

  @override
  String insightsOverIncomeBody(String amount, String month) {
    return '$amount came in in $month.';
  }

  @override
  String get insightsCameIn => 'Came in';

  @override
  String get insightsWentOut => 'Went out';

  @override
  String get insightsByCategory => 'By category';

  @override
  String get insightsSpentRow => 'Spent';

  @override
  String insightsSaveMonthly(String amount) {
    return '$amount a month';
  }

  @override
  String insightsSourceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get insightsOtherSources => 'Other';

  @override
  String get categoryPagePlaces => 'Places';

  @override
  String categoryPagePlaceMeta(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments · about $amount each',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get categoryPagePayments => 'Payments';

  @override
  String categoryPageAll(int count) {
    return 'All $count';
  }

  @override
  String get categoryPageSubcategories => 'By kind';

  @override
  String categoryPageBudget(String category) {
    return '$category budget';
  }

  @override
  String categoryPageBudgetLeft(String left, String limit) {
    return '$left left of $limit';
  }

  @override
  String categoryPageBudgetOver(String over, String limit) {
    return '$over over $limit';
  }

  @override
  String get categoryPageEmptyTitle => 'Nothing here this month';

  @override
  String get categoryPageEmptyMessage =>
      'No spending of this kind in this month yet.';

  @override
  String insightsWeekdayPlural(String weekday) {
    return '${weekday}s';
  }

  @override
  String get insightsPremiumTag => 'Premium';

  @override
  String get insightsPageErrorTitle => 'Insights did not load';

  @override
  String get insightsPageErrorMessage =>
      'Your payments are fine. This page is not.';

  @override
  String insightsChangeVs(String change, String month) {
    return '$change vs same days of $month';
  }

  @override
  String get comparePeriodTitle => 'Compare with';

  @override
  String comparePeriodMonthSub(String now, String then) {
    return '$now against $then';
  }

  @override
  String comparePeriodFullSub(String month) {
    return 'So far against all of $month';
  }

  @override
  String comparePeriodAverageSub(String from, String to) {
    return 'Same days, $from to $to';
  }

  @override
  String get comparePeriodCustomSub => 'Pick the dates';

  @override
  String get comparePremium => 'Premium';

  @override
  String compareLessNow(String amount) {
    return '$amount less this period.';
  }

  @override
  String compareMoreNow(String amount) {
    return '$amount more this period.';
  }

  @override
  String get compareSameNow => 'The same as before.';

  @override
  String get compareChartLabel =>
      'Spending so far, day by day, against the earlier period';

  @override
  String compareSeeDay(String day) {
    return 'See $day';
  }

  @override
  String get compareNowBar => 'Now';

  @override
  String get compareThenBar => 'Before';

  @override
  String get txnTitleReceived => 'Money received';

  @override
  String get txnTitleUnsorted => 'Not sorted';

  @override
  String get txnCountInTotals => 'Count in totals';

  @override
  String get txnCountsAsIncome => 'Counts as income';

  @override
  String txnUnsortedTitle(String amount) {
    return 'What was $amount for?';
  }

  @override
  String txnUnsortedBody(String when, String account) {
    return '$when, from $account.';
  }

  @override
  String get txnChooseCategory => 'Choose category';

  @override
  String get txnOwnMoney =>
      'Your own money moving. It is not in your spending.';

  @override
  String get txnCountAsSpending => 'Count it as spending';

  @override
  String get txnAddNote => 'Add a note';

  @override
  String get txnOriginalSms => 'Original SMS';

  @override
  String txnMonthReceived(String month) {
    return 'Received in $month';
  }

  @override
  String get saveBiggest => 'Biggest saving';

  @override
  String get saveSetBudget => 'Set a budget';

  @override
  String get saveAlsoWorth => 'Also worth it';

  @override
  String saveAlsoTotal(String amount) {
    return '$amount a month';
  }

  @override
  String get saveLockedBenefit =>
      'Premium opens every tip and the payments behind it.';

  @override
  String get catSheetIncomeTitle => 'What was this money?';

  @override
  String get catSheetCountsAsIncome => 'Counts as income';

  @override
  String catSheetRemember(String payee) {
    return 'Remember for $payee';
  }

  @override
  String get catSheetUseIt => 'Use it';

  @override
  String get habitsPartMorning => 'Morning';

  @override
  String get habitsPartNoon => 'Noon';

  @override
  String get habitsPartEvening => 'Evening';

  @override
  String get habitsPartNight => 'Night';

  @override
  String get habitsAll => 'All';

  @override
  String get habitsOutlined => 'Last 3 months. Outlined: your peak.';

  @override
  String habitsCellSemantics(String day, String part, String amount) {
    return '$day, $part: $amount';
  }

  @override
  String habitsWeekDays(int from, int to) {
    return '$from–$to';
  }

  @override
  String habitsWeekShare(int percent) {
    return '$percent%';
  }

  @override
  String get habitsFacts => 'Facts';

  @override
  String get habitsPatternsRow => 'Patterns to confirm';

  @override
  String patternIfYes(String category) {
    return 'If yes, new ones sort themselves as $category.';
  }

  @override
  String get patternReadDays => 'Days';

  @override
  String patternSeeAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'See all $count payments',
      one: 'See $count payment',
    );
    return '$_temp0';
  }

  @override
  String get patternChangeCategory => 'Change category';

  @override
  String get categorySaveAction => 'Save category';

  @override
  String categoryNameHint(int max) {
    return 'Up to $max characters';
  }

  @override
  String trendsSpentSoFar(String month) {
    return 'Spent in $month so far';
  }

  @override
  String trendsSpentIn(String month) {
    return 'Spent in $month';
  }

  @override
  String trendsBelowUsual(String amount) {
    return '$amount below a usual month.';
  }

  @override
  String trendsAboveUsual(String amount) {
    return '$amount above a usual month.';
  }

  @override
  String get trendsAtUsual => 'The same as a usual month.';

  @override
  String trendsOpenMonth(String month) {
    return 'Open $month';
  }

  @override
  String recurringInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'in 1 day',
      zero: 'today',
    );
    return '$_temp0';
  }

  @override
  String yearSpentIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Spent in the last $count months',
      one: 'Spent this month',
    );
    return '$_temp0';
  }

  @override
  String get yearColumnsLabel => 'Spending month by month';

  @override
  String yearAboveUsual(String amount, String usual) {
    return '$amount above a usual month of $usual.';
  }

  @override
  String yearBelowUsual(String amount, String usual) {
    return '$amount below a usual month of $usual.';
  }

  @override
  String get yearCalmDays => 'Calm days';

  @override
  String get yearCalmHint => 'days under budget';

  @override
  String yearCalmMonth(String month, int calm, int days) {
    return '$month: $calm of $days days were calm.';
  }

  @override
  String get yearLowestLabel => 'Lowest spend';

  @override
  String get yearOpenTrends => 'Open trends';

  @override
  String get milestoneReached => 'Reached';

  @override
  String get milestoneSeeRules => 'See your rules';

  @override
  String get milestoneNext => 'Next';

  @override
  String milestoneToGo(int count) {
    return '$count to go';
  }

  @override
  String milestoneOfTarget(int target) {
    return 'of $target';
  }

  @override
  String get trendsByCategory => 'By category';

  @override
  String trendsOnUsual(String percent) {
    return '$percent on usual';
  }

  @override
  String get trendsUsualNote => 'Dashed line: a usual month.';

  @override
  String get transactionsFilter => 'Filter';

  @override
  String get transactionsFilterMoney => 'Money';

  @override
  String get transactionsFilterCategory => 'Category';

  @override
  String get transactionsPickDates => 'Pick dates';

  @override
  String get transactionsOnlyUnsure => 'Only unsure payments';

  @override
  String transactionsShowPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count payments',
      one: 'Show 1 payment',
    );
    return '$_temp0';
  }

  @override
  String get transactionsPayments => 'Payments';

  @override
  String transactionsSpentIn(String month) {
    return 'Spent in $month';
  }

  @override
  String transactionsReceivedIn(String month) {
    return 'Received in $month';
  }

  @override
  String get transactionsAlmost => 'Almost matched';

  @override
  String transactionsNearReceived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nothing received, but $count paid',
      one: 'Nothing received, but 1 paid',
    );
    return '$_temp0';
  }

  @override
  String transactionsNearSpent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nothing spent, but $count received',
      one: 'Nothing spent, but 1 received',
    );
    return '$_temp0';
  }

  @override
  String get transactionsShowThose => 'Show those';

  @override
  String get categorySearchOnly => 'Search categories';

  @override
  String get addYesterday => 'Yesterday';

  @override
  String get addPickDate => 'Pick a date';

  @override
  String get addWhat => 'What was it, or a note';

  @override
  String get addWhoFrom => 'Who from, or a note';

  @override
  String askTitle(String amount, String category) {
    return '$amount for $category?';
  }

  @override
  String askTitleNoGuess(String amount) {
    return '$amount, what was it?';
  }

  @override
  String askYesCategory(String category) {
    return 'Yes, $category';
  }

  @override
  String askPayments(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String askToAnswer(int n) {
    return '$n to answer';
  }

  @override
  String askLinkTitle(int n, String name) {
    return '$n payments with $name';
  }

  @override
  String askLinkBody(String net) {
    return 'Count these as one? $net.';
  }

  @override
  String get askCountAsOne => 'Count as one';

  @override
  String get askKeepApart => 'Keep apart';

  @override
  String get askSeeLinked => 'See them';

  @override
  String get askSeeAllLinked => 'All linked';

  @override
  String askGapReceived(String amount) {
    return '$amount came in without a message';
  }

  @override
  String askGapSpent(String amount) {
    return '$amount went out without a message';
  }

  @override
  String askGapAccount(String bank, String account) {
    return '$bank ••$account';
  }

  @override
  String homeWaveSpent(String month) {
    return 'Spending by day in $month';
  }

  @override
  String homeWaveReceived(String month) {
    return 'Money received by day in $month';
  }

  @override
  String homeDayValue(String date, String amount) {
    return '$date, $amount';
  }

  @override
  String homeDayPayments(int n, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments on $date',
      one: '1 payment on $date',
      zero: 'No payments on $date',
    );
    return '$_temp0';
  }

  @override
  String get homeWholeMonth => 'Whole month';

  @override
  String get homeAllPayments => 'All payments';

  @override
  String get homeOwedLabel => 'Owed to you';

  @override
  String get homeReadingTitle => 'Reading your messages';

  @override
  String homeReadingCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n messages read',
      one: '1 message read',
    );
    return '$_temp0';
  }

  @override
  String get homeReadingWords => 'Totals appear when Fincy has read them all.';

  @override
  String get homeReadingFoot =>
      'Messages are read on this phone. Their text never leaves it.';

  @override
  String get homeErrorBank => 'Bank messages';

  @override
  String get homeErrorUntouched => 'Untouched';

  @override
  String get homeErrorSaved => 'Saved payments';

  @override
  String get homeErrorNotLoading => 'Not loading';

  @override
  String homeErrorTotals(String month) {
    return '$month totals';
  }

  @override
  String get homeErrorHidden => 'Hidden for now';

  @override
  String get homeErrorHelp => 'Get help';

  @override
  String get homeImportStatement => 'Import a statement';

  @override
  String get chooserSheetTitle => 'Add or split';

  @override
  String get chooserSplitBill => 'Split a bill';

  @override
  String get chooserSplitBody => 'Share a payment with people.';

  @override
  String get chooserAddPayment => 'Add a payment';

  @override
  String get chooserAddReceived => 'Add money received';

  @override
  String get inboxEarlier => 'Earlier';

  @override
  String get inboxNew => 'New';

  @override
  String get inboxClearTitle => 'Clear the inbox?';

  @override
  String get inboxClearMessage => 'Your payments stay. Only these notices go.';

  @override
  String get inboxClearCancel => 'Keep them';

  @override
  String get inboxArrives => 'These show up here when they happen.';

  @override
  String get inboxArrivesPayments => 'Payments';

  @override
  String get inboxArrivesPaymentsWhen => 'As you pay';

  @override
  String get inboxArrivesPatterns => 'Patterns';

  @override
  String get inboxArrivesPatternsWhen => 'A new routine';

  @override
  String calendarCompare(String month) {
    return 'Compare with $month';
  }

  @override
  String get calendarDaySheet => 'One day';

  @override
  String get calendarDayBefore => 'Day before';

  @override
  String get calendarDayAfter => 'Day after';

  @override
  String justPaidOpenCount(int n) {
    return '$n left';
  }

  @override
  String get todayReview => 'Review';

  @override
  String todayLess(String amount) {
    return '$amount less than a usual day';
  }

  @override
  String todayMore(String amount) {
    return '$amount more than a usual day';
  }

  @override
  String get todaySameAsUsual => 'The same as a usual day';

  @override
  String get todayBar => 'Today';

  @override
  String get todayUsualBar => 'Usual';

  @override
  String todayConfirmed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments confirmed.',
      one: '1 payment confirmed.',
    );
    return '$_temp0';
  }

  @override
  String todayDealt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n payments dealt with today.',
      one: '1 payment dealt with today.',
    );
    return '$_temp0 New payments show up here.';
  }

  @override
  String get todayTotal => 'Total';

  @override
  String get todayUsualDay => 'A usual day';

  @override
  String get balanceAskReceived => 'Did you receive this?';

  @override
  String get balanceAskSpent => 'Did you spend this?';

  @override
  String balanceAddAmount(String amount) {
    return 'Add $amount';
  }

  @override
  String get balanceEdit => 'Edit';

  @override
  String get balanceEditLabel => 'Edit the amount';

  @override
  String get linkedCountedAsOne => 'Counted as one';

  @override
  String get linkedKeptApart => 'Kept apart';

  @override
  String get statementYourStatement => 'Your statement';

  @override
  String get statementTapToChoose => 'Tap to choose a PDF';

  @override
  String get statementPrivacy =>
      'Fincy reads it on this phone. The file and its text are not kept or sent anywhere.';

  @override
  String statementMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fincy missed $count payments',
      one: 'Fincy missed 1 payment',
      zero: 'Nothing to add',
    );
    return '$_temp0';
  }

  @override
  String statementAlready(int count) {
    return '$count already in Fincy';
  }

  @override
  String get statementChange => 'Change';

  @override
  String statementUseBank(String bank) {
    return 'Use $bank';
  }

  @override
  String get statementSeePayments => 'See payments';

  @override
  String get askSeeInvites => 'See invites';

  @override
  String get homeTabSpent => 'Spent';

  @override
  String get homeTabReceived => 'Received';

  @override
  String get homeAddByHand => 'Add by hand';

  @override
  String get splitsOverallGet => 'Overall you get back';

  @override
  String get splitsOverallOwe => 'Overall you owe';

  @override
  String splitsComingGoing(String owed, String owe) {
    return '$owed coming in, $owe going out';
  }

  @override
  String get splitsToCollect => 'To collect';

  @override
  String get splitsToPay => 'To pay';

  @override
  String get splitsEveryoneElse => 'Everyone else';

  @override
  String splitsInvitesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invites are waiting',
      one: '1 invite is waiting',
    );
    return '$_temp0';
  }

  @override
  String get invitesTitle => 'Invites';

  @override
  String get invitesEmptyTitle => 'No invites';

  @override
  String get invitesEmptyMessage => 'Invites from your friends show here.';

  @override
  String invitesJoin(String group) {
    return 'Join $group';
  }

  @override
  String get invitesSplitWithMe => 'Split with me';

  @override
  String invitesByline(String name, String date) {
    return '$name · $date';
  }

  @override
  String get splitsBalancesButton => 'Balances';

  @override
  String get splitsSearchHint => 'Title, person or amount';

  @override
  String get splitsWhoPaid => 'Who paid';

  @override
  String splitsWhoPaidNamed(String name) {
    return '$name paid';
  }

  @override
  String get splitsAnyone => 'Anyone';

  @override
  String get splitsDateChip => 'Date';

  @override
  String get splitsAnyDate => 'Any date';

  @override
  String get splitsDayToday => 'Today';

  @override
  String get splitsDayYesterday => 'Yesterday';

  @override
  String get splitsPickDates => 'Pick dates';

  @override
  String get splitsUnsettled => 'Unsettled';

  @override
  String get splitsClearFilters => 'Clear filters';

  @override
  String get splitsNoMatches => 'No matches';

  @override
  String get splitsNoMatchesBody => 'Try another search or clear the filters.';

  @override
  String get splitsNothingUnsettled => 'Nothing is unsettled in this group.';

  @override
  String get splitsSearchOlder => 'Search older splits';

  @override
  String get splitsEveryoneSettled => 'Everyone is settled up';

  @override
  String get splitsEmptySplitSub => 'From a payment, or type an amount';

  @override
  String get splitsEmptyGroupSub => 'Trips, flats, anything you share';

  @override
  String get splitsEmptyInviteTitle => 'Invite friends';

  @override
  String get splitsEmptyInviteSub => 'You both get 30 days of Premium';

  @override
  String get splitsAnotherColour => 'Another colour';

  @override
  String get addPersonAdd => 'Add';

  @override
  String get inviteEmailSub => 'Choose an address';

  @override
  String get inviteMoreSub => 'Any app on this phone';

  @override
  String get balanceGapMessageWhy =>
      'Your balance changed and no message said why.';

  @override
  String get linkedCountSeparately => 'Count separately';

  @override
  String get linkedAddOrRemove => 'Add or remove payments';

  @override
  String get linkedRemove => 'Remove';

  @override
  String get linkedKeepApart => 'Keep apart';

  @override
  String linkedCountAsOne(int count) {
    return 'Count $count as one';
  }

  @override
  String linkedSetsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets left',
      one: '1 set left',
    );
    return '$_temp0';
  }

  @override
  String linkedSetsLookOne(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets of payments look like one',
      one: '1 set of payments looks like one',
    );
    return '$_temp0';
  }

  @override
  String get linkedTotalsWait => 'Your totals do not change until you say so.';

  @override
  String get linkedReviewThem => 'Review them';

  @override
  String get linkedAsksHere => 'Fincy asks here when payments look like one.';

  @override
  String get linkedSeeAllPayments => 'See all payments';

  @override
  String get linkedCountAsOneHint => 'Count as one';

  @override
  String get budgetsCanSpend => 'You can spend';

  @override
  String budgetsPerDayUntil(String date, String limit) {
    return 'a day until $date and stay inside your $limit.';
  }

  @override
  String get budgetsOverBy => 'You are over by';

  @override
  String budgetsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets',
      one: '1 budget',
    );
    return '$_temp0';
  }

  @override
  String budgetsOverOf(String limit) {
    return 'over the $limit limit';
  }

  @override
  String get budgetsWeek => 'This week';

  @override
  String get budgetsFinished => 'Finished';

  @override
  String get budgetsStartOne => 'Or start with one category';

  @override
  String get budgetsSuggestedAll => 'Suggested for everything';

  @override
  String budgetsSuggestMonthly(String basis) {
    return 'a month. $basis.';
  }

  @override
  String get budgetOpenHint => 'Opens the budget';

  @override
  String budgetNamed(String name) {
    return '$name budget';
  }

  @override
  String get budgetSaved => 'Budget saved';

  @override
  String get budgetUndo => 'Undo';

  @override
  String get budgetKeep => 'Keep';

  @override
  String budgetDetailOver(String spent, String limit) {
    return 'over. $spent spent of $limit.';
  }

  @override
  String budgetDetailLeft(String spent, String limit) {
    return 'left. $spent spent of $limit.';
  }

  @override
  String budgetLimitLine(String limit) {
    return 'Limit $limit';
  }

  @override
  String get budgetToday => 'Today';

  @override
  String get budgetTouchLine => 'Touch the line to see a day';

  @override
  String budgetDaySpent(String amount) {
    return '$amount that day';
  }

  @override
  String get budgetDayNothing => 'nothing that day';

  @override
  String budgetPayments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get budgetAllDays => 'All days';

  @override
  String get budgetNoPaymentsDay => 'No payments this day';

  @override
  String budgetPace(String period, String amount) {
    return 'At this pace $period ends near $amount.';
  }

  @override
  String get budgetPaceWeek => 'this week';

  @override
  String get budgetPaceDates => 'the budget';

  @override
  String get budgetChangeLimit => 'Change limit';

  @override
  String budgetStarts(String date) {
    return 'Starts $date';
  }

  @override
  String get budgetOlderHidden => 'Older payments are part of Premium.';

  @override
  String get budgetGone => 'This budget is gone';

  @override
  String get budgetGoneMessage => 'It may have been removed.';

  @override
  String get budgetGoneAction => 'See budgets';

  @override
  String budgetUseSuggestion(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'from your last $months months',
      one: 'from your last month',
    );
    return 'Use $amount, $_temp0';
  }

  @override
  String get budgetCustom => 'Custom';

  @override
  String get budgetCustomTitle => 'Custom budget';

  @override
  String get budgetName => 'Name';

  @override
  String get budgetNameHint => 'Eating out, Goa trip';

  @override
  String get budgetCovers => 'What it covers';

  @override
  String get budgetAddPayees => 'Add payees';

  @override
  String get budgetAddPayeesSub => 'Shops or people you pay';

  @override
  String budgetPayeesChosen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payees chosen',
      one: '1 payee chosen',
    );
    return '$_temp0';
  }

  @override
  String get budgetHowLong => 'How long';

  @override
  String get budgetWeekly => 'Week';

  @override
  String get budgetMonthly => 'Month';

  @override
  String get budgetDates => 'Dates';

  @override
  String get budgetPickDates => 'Pick the dates';

  @override
  String budgetDatesSpan(String from, String to) {
    return '$from to $to';
  }

  @override
  String get budgetSetAmount => 'Set the amount';

  @override
  String get budgetNeedName => 'Give the budget a name';

  @override
  String get budgetNeedCover => 'Choose a category or a payee';

  @override
  String get budgetNeedDates => 'Choose the dates';

  @override
  String get budgetDatesTooLong => 'Choose a shorter run of dates';

  @override
  String get budgetNeedChoice => 'Choose what it applies to';

  @override
  String get budgetAmountTitle => 'Amount';

  @override
  String get budgetEveryWeek => 'Every week';

  @override
  String get budgetEveryMonth => 'Every month';

  @override
  String budgetAlreadySpent(String amount) {
    return '$amount already spent on these';
  }

  @override
  String get budgetPayeeSearch => 'Search payees';

  @override
  String get budgetChoosePayees => 'Choose payees';

  @override
  String budgetNoPayee(String query) {
    return 'No payee called “$query”';
  }

  @override
  String get budgetNoPayeesYet => 'No payments to pick a payee from yet';

  @override
  String get budgetDone => 'Done';

  @override
  String budgetDoneCount(int count) {
    return 'Done, $count chosen';
  }

  @override
  String budgetMeansLeft(String amount, String perDay) {
    return '$amount left, about $perDay a day';
  }

  @override
  String budgetMeansLeftOnly(String amount) {
    return '$amount left';
  }

  @override
  String budgetMeansOver(String amount) {
    return '$amount over already this month';
  }

  @override
  String get budgetMoreCategories => 'More';

  @override
  String profileCardStats(int months, int payments) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: '1 month',
    );
    String _temp1 = intl.Intl.pluralLogic(
      payments,
      locale: localeName,
      other: '$payments payments',
      one: '1 payment',
    );
    return '$_temp0 tracked · $_temp1';
  }

  @override
  String profileCardSaved(int percent) {
    return 'Saved $percent% of last month\'s money in.';
  }

  @override
  String profileBanksNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
      zero: 'None seen yet',
    );
    return '$_temp0';
  }

  @override
  String get profileRecurringNote => 'What repeats';

  @override
  String get profileLinked => 'Linked';

  @override
  String get profileLinkedNote => 'Money that cancels';

  @override
  String get editProfilePhone => 'Phone';

  @override
  String get editProfilePhoneNote =>
      'You sign in with this number, so it cannot be changed here.';

  @override
  String get banksBalanceChecks => 'Balance checks';

  @override
  String get banksBalanceChecksSub => 'Money that moved without a message';

  @override
  String get banksSupportedRowSub => 'What else Fincy can read';

  @override
  String get banksAddStatement => 'Add a bank statement';

  @override
  String get premiumBrand => 'Fincy Premium';

  @override
  String get helpHero => 'What do you need a hand with?';

  @override
  String get tabOrderOpensOn => 'Fincy opens on';

  @override
  String tabOrderMoveUp(String tab) {
    return 'Move $tab up';
  }

  @override
  String tabOrderMoveDown(String tab) {
    return 'Move $tab down';
  }

  @override
  String get settingsLook => 'Look';

  @override
  String get settingsAlertsAndSafety => 'Alerts and safety';

  @override
  String get importCardTitle => 'A payment missing?';

  @override
  String get paywallClose => 'Close';

  @override
  String get bankSampleIntro =>
      'You can add one message from the bank. Account numbers, card numbers and amounts are turned into zeros on this phone, before anything is sent.';

  @override
  String get bankSampleField => 'One message from the bank';

  @override
  String get bankSamplePaste => 'Paste';

  @override
  String get bankSamplePreview => 'What will be sent';

  @override
  String get bankSampleEmpty =>
      'Nothing yet. Paste a message and it shows here with its numbers hidden.';

  @override
  String get bankSampleRefused =>
      'This message cannot be sent. Codes and login messages stay on your phone.';

  @override
  String get bankSampleInclude => 'Send this masked message with my request';

  @override
  String get bankSampleNote =>
      'Names and UPI IDs are hidden where Fincy can spot them. Read the preview before you send.';

  @override
  String get welcomeBodyIos =>
      'Fincy reads your bank emails and statements on this phone. It asks only when unsure, and splits bills with friends.';

  @override
  String get welcomeExample => 'An example, not your money';

  @override
  String get welcomeExampleTotal => 'Spent this month';

  @override
  String get welcomeExampleAmount => '₹24,759';

  @override
  String get welcomeExampleCab => 'Cab ride';

  @override
  String get welcomeExampleCabAmount => '₹184';

  @override
  String get welcomeExamplePower => 'Electricity bill';

  @override
  String get welcomeExamplePowerAmount => '₹1,264';

  @override
  String get welcomeExampleTea => 'Tea stall';

  @override
  String get welcomeExampleTeaAmount => '₹172';

  @override
  String get welcomeExampleGroceries => 'Groceries';

  @override
  String get welcomeExampleGroceriesAmount => '₹491';

  @override
  String get signInPhoneDigits => '10 digits';

  @override
  String get practiceTitle => 'Swipe right for yes, left for later.';

  @override
  String get practiceBody =>
      'When Fincy is not sure, it asks. Try it on this card.';

  @override
  String get practiceWho => 'Example: Ramesh Kumar';

  @override
  String get practiceQuestion => '₹640 for groceries?';

  @override
  String get practiceWhy =>
      'Yesterday, 9:42 pm. Your last 4 payments to Ramesh were groceries.';

  @override
  String get practiceYes => 'Yes';

  @override
  String get practiceLater => 'Later';

  @override
  String get practiceDoneYes => 'That is a yes. Fincy saves it and learns.';

  @override
  String get practiceDoneLater => 'Left for later. Fincy asks again.';

  @override
  String get disclosurePromise => 'Your messages stay on this phone.';

  @override
  String get lockTouch => 'Touch to unlock';

  @override
  String get emailSampleLabel => 'Example';

  @override
  String get emailSampleFrom => 'From alerts@yourbank.com';

  @override
  String get emailSampleSubject => 'Transaction alert for card ••1234';

  @override
  String get emailSampleAmount => '₹1,299';

  @override
  String get emailSamplePayee => 'Online shopping';

  @override
  String get notifSampleApp1 => 'A payment app';

  @override
  String get notifSample1 => 'You paid ₹180 to a tea stall';

  @override
  String get notifSampleApp2 => 'Your bank app';

  @override
  String get notifSample2 => '₹1,264 debited for electricity';

  @override
  String get notifSampleClock => '9:41';

  @override
  String importSpentIn(String month) {
    return 'Spent in $month';
  }

  @override
  String get popupSignInWhy => 'Your number is how friends find you.';

  @override
  String popupSavedAs(String category) {
    return 'Saved as $category';
  }

  @override
  String popupSavedLine(String amount, String payee) {
    return '$amount to $payee';
  }

  @override
  String get popupFailedTitle => 'That did not save';

  @override
  String popupFailedBody(String category, String amount) {
    return 'Your answer, $category for $amount, is still here.';
  }

  @override
  String get settingsAlertsRowSub => 'New payments, as they happen';

  @override
  String get settingsNotificationsSub => 'What lands in your inbox';

  @override
  String get settingsPrivacySub => 'What is read, what stays';

  @override
  String get settingsCategoriesSub => 'Add, rename, remove';

  @override
  String get settingsData => 'Messages, statements, export';

  @override
  String get settingsDataIos => 'Statements and export';

  @override
  String get settingsDataSub => 'Read again, import or export';

  @override
  String get settingsDataSubIos => 'Import or export';

  @override
  String get settingsAddPayment => 'Add a payment';

  @override
  String get settingsAddPaymentSub => 'Cash or anything Fincy missed';

  @override
  String get themePaper => 'Paper';

  @override
  String get themeInk => 'Ink';

  @override
  String get themeMatchPhone => 'Match the phone';

  @override
  String get themeMatchPhoneSub => 'Switches with light and dark mode';

  @override
  String get themeMatchTime => 'Follow the time of day';

  @override
  String get themeMatchTimeSub => 'Paper by day, Ink by night';

  @override
  String get alertsTurnOn => 'Turn on alerts';

  @override
  String get alertsHead => 'Know the moment you pay';

  @override
  String get alertsHeadSub =>
      'Split it or change its category right from the alert.';

  @override
  String get alertsTextStays => 'The message text never leaves this phone.';

  @override
  String get securityLocked => 'Fincy is locked behind you';

  @override
  String get securityOpen => 'Fincy opens without a lock';

  @override
  String get securityUnavailable => 'This phone cannot lock Fincy';

  @override
  String get securityTurnOff => 'Turn lock off';

  @override
  String get securityTurnOn => 'Turn lock on';

  @override
  String get securityAfter =>
      'With the lock on, Fincy asks again after a minute in the background.';

  @override
  String get signOutStay => 'Stay signed in';

  @override
  String get signOutAllTitle => 'Sign out everywhere?';

  @override
  String get signOutAllNote => 'Every device is signed out.';

  @override
  String get deleteHeading => 'This cannot be undone';

  @override
  String get deleteGoneTitle => 'Deleted for good';

  @override
  String get deleteGoneAccount =>
      'Your account and everything stored on our servers';

  @override
  String get deleteGonePhone => 'The payments on this phone';

  @override
  String get deleteKeep => 'Keep it';

  @override
  String get accountDeletedHead => 'Account deleted';

  @override
  String get accountDeletedTitle => 'Go well.';

  @override
  String get accountDeletedBody =>
      'Your account and everything on our servers are deleted, and the payments on this phone are cleared.';

  @override
  String get accountDeletedStart => 'Back to the start';

  @override
  String get privacyReadsHead => 'Fincy reads';

  @override
  String get privacyStaysHead => 'It stays here';

  @override
  String get privacyStays => 'Your payments and categories stay on this phone.';

  @override
  String get privacySplitsHead => 'Only splits travel';

  @override
  String get privacySplits =>
      'Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.';

  @override
  String get notifyInstant => 'Instant';

  @override
  String get dataInOut => 'Bring in or take out';

  @override
  String get dataAddByHand => 'Add by hand';

  @override
  String get gmailStoppedBanner => 'Gmail stopped sharing bank emails';

  @override
  String get gmailLinkAgain => 'Link again';

  @override
  String get gmailLinked => 'Gmail linked';

  @override
  String get emailKeepLinked => 'Keep linked';

  @override
  String get helpSeeBanks => 'See your banks';

  @override
  String get helpSeePrivacy => 'See data and privacy';

  @override
  String get helpSeePlan => 'See your plan';

  @override
  String get helpOther => 'Other questions';

  @override
  String rulePreview(String name, String category) {
    return '$name is $category';
  }

  @override
  String get ruleNewCategory => 'New category';

  @override
  String get ruleRemove => 'Remove rule';

  @override
  String get ruleForgetTitle => 'Forget this rule?';

  @override
  String ruleForgetMessage(String name) {
    return 'Payments to $name may ask again. Ones you sorted one by one stay as they are.';
  }

  @override
  String get ruleForget => 'Forget';

  @override
  String get ruleKeep => 'Keep';

  @override
  String get emailFactReads => 'Only bank alert emails';

  @override
  String get emailFactStays => 'Stays on this phone';

  @override
  String get helpShortTitle => 'Help';

  @override
  String get helpTopic1 => 'Messages';

  @override
  String get helpTopic2 => 'Privacy';

  @override
  String get helpTopic3 => 'Splits';

  @override
  String get helpTopic4 => 'Premium';

  @override
  String dayWithYear(String day, String year) {
    return '$day $year';
  }

  @override
  String get calendarNoReceived => 'Nothing received';

  @override
  String get todayNotCounted => 'Not in the total';

  @override
  String trendsYearTotal(int count, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months: $total',
      one: 'One month: $total',
    );
    return '$_temp0';
  }

  @override
  String get planCompareLink => 'Compare';

  @override
  String get planCompareTitle => 'Free and Premium';

  @override
  String planComparePrices(String yearly, String monthly) {
    return '$yearly a year or $monthly a month';
  }

  @override
  String get planFreeKeeps => 'Free keeps';

  @override
  String get planKeepHome => 'Home and this month\'s spending';

  @override
  String planKeepPayments(int months) {
    return 'Payments and search, last $months months';
  }

  @override
  String get planKeepSorting => 'Automatic sorting';

  @override
  String get planKeepInsights => 'Insights for this and last month';

  @override
  String get planKeepBudget => 'One overall budget';

  @override
  String planKeepSplits(int free, int wait) {
    return '$free splits a day, then $wait more after a 10 second wait';
  }

  @override
  String get planUsageSplits => 'Splits today';

  @override
  String planUsageOf(int used, int limit) {
    return '$used of $limit';
  }

  @override
  String get planUsageHistory => 'History';

  @override
  String planUsageLast(int months) {
    return 'Last $months months';
  }

  @override
  String get planUsageBudgets => 'Budgets';

  @override
  String get planUsageOne => 'One overall';

  @override
  String get planTableWhat => 'What you get';

  @override
  String get planTableYours => 'Yours';

  @override
  String get planTableHome => 'Home, payments and search';

  @override
  String get planTableInsights => 'Insights, this and last month';

  @override
  String planTableMonths(int months) {
    return '$months mo';
  }

  @override
  String get planTableAll => 'All';

  @override
  String get planTableTrends => 'Trends and cash flow';

  @override
  String get planTableYear => 'Year view';

  @override
  String get planTableCategory => 'Category budgets';

  @override
  String get planTableRecurring => 'Recurring detection';

  @override
  String get planTableExport => 'CSV export';

  @override
  String get planTableSplits => 'Splits a day';

  @override
  String planTableSplitsFree(int free, int wait) {
    return '$free + $wait';
  }

  @override
  String get planTableNoLimit => 'No limit';

  @override
  String get planIncluded => 'Included';

  @override
  String get planNotIncluded => 'Not included';

  @override
  String get paywallYearlyName => 'Yearly';

  @override
  String get paywallMonthlyName => 'Monthly';

  @override
  String get paywallYearlySave => 'Billed once a year · Save 33%';

  @override
  String deleteOwed(String amount) {
    return '$amount is still owed to you.';
  }

  @override
  String deleteOwe(String amount) {
    return 'You owe $amount.';
  }

  @override
  String get deleteSettleFirst => 'Settle up first';

  @override
  String get deleteOpenSplits => 'Open splits';

  @override
  String budgetsMonthLeft(String amount) {
    return 'Month: $amount left';
  }

  @override
  String categoryPayments(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 in $month';
  }

  @override
  String get termsSummaryTitle => 'Summary';

  @override
  String get termsSummary =>
      'Fincy keeps your payments and categories on this phone. Splits with people on Fincy are kept on our server.';

  @override
  String linkedSetsWords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'sets of payments look like one',
      one: 'set of payments looks like one',
    );
    return '$_temp0';
  }

  @override
  String linkedDeckLine(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 · $amount';
  }

  @override
  String transactionsNearDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Nothing in these dates, but $count at other times',
      one: 'Nothing in these dates, but 1 at another time',
    );
    return '$_temp0';
  }

  @override
  String transactionsNearTook(String who, String amount) {
    return '$who took $amount';
  }

  @override
  String transactionsNearSent(String who, String amount) {
    return '$who sent $amount';
  }

  @override
  String transactionsNearPaidOut(String amount) {
    return 'You paid $amount';
  }

  @override
  String transactionsNearGotIn(String amount) {
    return 'You received $amount';
  }

  @override
  String transactionsNearSentence(String words) {
    return '$words.';
  }

  @override
  String get habitsAllRounded => 'All, rounded to whole rupees';

  @override
  String get balanceByAccount => 'By account';

  @override
  String dateShow(String range) {
    return 'Show $range';
  }

  @override
  String transactionsRangeSpent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'spent · $count payments',
      one: 'spent · 1 payment',
    );
    return '$_temp0';
  }

  @override
  String transactionsRangeReceived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'received · $count payments',
      one: 'received · 1 payment',
    );
    return '$_temp0';
  }

  @override
  String get statementSpentMissing => 'spent and not counted yet';

  @override
  String get statementReceivedMissing => 'received and not counted yet';

  @override
  String statementAlsoReceived(String amount) {
    return 'Also $amount received';
  }

  @override
  String get statementUntickAll => 'Untick all';

  @override
  String get statementTickAll => 'Tick all';

  @override
  String get statementNoName => 'No name';

  @override
  String get settleChangedSquare =>
      'The balance changed: you are all square now.';

  @override
  String settleChangedTheyOwe(String name, String amount) {
    return 'The balance changed: $name now owes you $amount.';
  }

  @override
  String settleChangedYouOwe(String name, String amount) {
    return 'The balance changed: you now owe $name $amount.';
  }

  @override
  String get splitNoShareTitle => 'No share';

  @override
  String splitNoShareMessage(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$names have no share: they were added after the amounts were set.',
      one: '$names has no share: they were added after the amounts were set.',
    );
    return '$_temp0';
  }

  @override
  String get splitNoShareSave => 'Save without them';

  @override
  String get splitNoShareChange => 'Change the split';
}
