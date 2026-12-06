import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// The app name, shown on the placeholder home.
  ///
  /// In en, this message translates to:
  /// **'Fincy'**
  String get appName;

  /// Screen reader label for an amount spent. The amount is already grouped, for example 1,250.50.
  ///
  /// In en, this message translates to:
  /// **'minus {amount} rupees'**
  String amountSpentLabel(String amount);

  /// Screen reader label for an amount received.
  ///
  /// In en, this message translates to:
  /// **'plus {amount} rupees'**
  String amountReceivedLabel(String amount);

  /// Screen reader label for an amount with no direction.
  ///
  /// In en, this message translates to:
  /// **'{amount} rupees'**
  String amountLabel(String amount);

  /// Bottom navigation tab: home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// Bottom navigation tab: spending insights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get tabInsights;

  /// Bottom navigation tab: budgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get tabBudgets;

  /// Bottom navigation tab: shared expenses.
  ///
  /// In en, this message translates to:
  /// **'Splits'**
  String get tabSplits;

  /// Screen reader label of the + button while the chooser is closed.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get navNew;

  /// Screen reader label of the + button while the chooser is open.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get navClose;

  /// Title of the + chooser card above the recent payments.
  ///
  /// In en, this message translates to:
  /// **'Split a recent payment'**
  String get chooserTitle;

  /// Chooser action: start a split.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get chooserSplit;

  /// Chooser action: add an expense by hand.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get chooserAddExpense;

  /// Payee shown on a recent payment with no merchant name.
  ///
  /// In en, this message translates to:
  /// **'Unknown payee'**
  String get chooserUnknownPayee;

  /// Screen reader label of a recent payment chip. The amount is formatted, for example ₹250.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {amount}'**
  String chooserRecentLabel(String payee, String amount);

  /// Title of the sheet shown for a feature that is not built yet.
  ///
  /// In en, this message translates to:
  /// **'{feature} is coming soon'**
  String comingSoonTitle(String feature);

  /// Body of the coming-soon sheet.
  ///
  /// In en, this message translates to:
  /// **'We are still building this. Everything else keeps working.'**
  String get comingSoonBody;

  /// Button that closes the coming-soon sheet.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get comingSoonClose;

  /// Title of the transaction detail screen.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get transactionTitle;

  /// Plain notice shown once when the local database could not be opened.
  ///
  /// In en, this message translates to:
  /// **'Fincy could not open your saved data on this device, so it started fresh.'**
  String get freshStartNotice;

  /// Title shown for an unknown route.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFoundTitle;

  /// Message shown for an unknown route.
  ///
  /// In en, this message translates to:
  /// **'That screen does not exist.'**
  String get notFoundMessage;

  /// Button on the not-found screen.
  ///
  /// In en, this message translates to:
  /// **'Go home'**
  String get notFoundAction;

  /// Home greeting before noon.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGreetingMorning;

  /// Home greeting from noon to 5 pm.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGreetingAfternoon;

  /// Home greeting from 5 pm.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGreetingEvening;

  /// Shown while the ledger loads.
  ///
  /// In en, this message translates to:
  /// **'Loading your transactions'**
  String get homeLoading;

  /// Title of the Home error state.
  ///
  /// In en, this message translates to:
  /// **'Could not load your transactions'**
  String get homeErrorTitle;

  /// Message of the Home error state.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong reading the data on this phone.'**
  String get homeErrorMessage;

  /// Retry button of the Home error state.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get homeErrorRetry;

  /// Title of the Home empty state.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get homeEmptyTitle;

  /// Message of the Home empty state on Android.
  ///
  /// In en, this message translates to:
  /// **'New bank messages show up here once Fincy has read them.'**
  String get homeEmptyMessage;

  /// Message of the Home empty state on iPhone.
  ///
  /// In en, this message translates to:
  /// **'SMS tracking on iPhone comes later.'**
  String get homeEmptyIos;

  /// Title of the Home state when SMS access is missing.
  ///
  /// In en, this message translates to:
  /// **'Allow SMS access'**
  String get homePermissionTitle;

  /// Message of the Home state when SMS access is missing.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads your bank messages on this phone to find your transactions.'**
  String get homePermissionMessage;

  /// Button that starts the SMS access flow.
  ///
  /// In en, this message translates to:
  /// **'Allow SMS access'**
  String get homePermissionAction;

  /// Banner on Home when the last check for new bank messages failed but the ledger has data.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check new messages'**
  String get homeImportFailedTitle;

  /// Button on the Home banner that checks for new bank messages again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get homeImportFailedAction;

  /// Label above the Home hero amount when it shows spending.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}'**
  String heroSpentLabel(String month);

  /// Label above the Home hero amount when it shows income.
  ///
  /// In en, this message translates to:
  /// **'Received in {month}'**
  String heroReceivedLabel(String month);

  /// Spoken label of the swap button while spent is shown.
  ///
  /// In en, this message translates to:
  /// **'Show received'**
  String get heroSwapToReceived;

  /// Spoken label of the swap button while received is shown.
  ///
  /// In en, this message translates to:
  /// **'Show spent'**
  String get heroSwapToSpent;

  /// Hero pill: spending fell against last month.
  ///
  /// In en, this message translates to:
  /// **'{percent}% less than {month}'**
  String heroLess(int percent, String month);

  /// Hero pill: spending rose against last month.
  ///
  /// In en, this message translates to:
  /// **'{percent}% more than {month}'**
  String heroMore(int percent, String month);

  /// Hero pill: spending equals last month.
  ///
  /// In en, this message translates to:
  /// **'Same as {month}'**
  String heroSame(String month);

  /// Spoken by screen readers for the Home hero when the month summary failed to load.
  ///
  /// In en, this message translates to:
  /// **'Could not read this month\'s total.'**
  String get heroUnavailable;

  /// Spoken by screen readers for the Home hero while the month summary loads.
  ///
  /// In en, this message translates to:
  /// **'Loading this month\'s total.'**
  String get heroLoading;

  /// Hero pill on the received view: transactions with an unknown direction.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction to review} other{{count} transactions to review}}'**
  String heroToReview(int count);

  /// Home action that adds an expense.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get homeAdd;

  /// Home action that splits a payment.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get homeSplit;

  /// Title of the weekly spending card.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get weekTitle;

  /// Caption of the weekly card.
  ///
  /// In en, this message translates to:
  /// **'{amount} spent · {day} highest'**
  String weekSummary(String amount, String day);

  /// Caption of the weekly card with no spending.
  ///
  /// In en, this message translates to:
  /// **'Nothing spent this week yet'**
  String get weekEmpty;

  /// Title of the recent transactions list.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentTitle;

  /// Shown when a transaction has no payee.
  ///
  /// In en, this message translates to:
  /// **'Unknown payee'**
  String get unknownPayee;

  /// Direction pill of a debit.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get txnDirectionSpent;

  /// Direction pill of a credit.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get txnDirectionReceived;

  /// Direction pill when the direction is unknown.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get txnDirectionReview;

  /// Detail row label: date and time.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get txnWhen;

  /// Detail row value: date and time.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String txnWhenValue(String date, String time);

  /// Detail row label for a debit.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get txnPaidFrom;

  /// Detail row label for a credit.
  ///
  /// In en, this message translates to:
  /// **'Received in'**
  String get txnReceivedIn;

  /// Detail row label when the direction is unknown.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get txnAccount;

  /// Bank name and last four digits of the account.
  ///
  /// In en, this message translates to:
  /// **'{bank} ••{last4}'**
  String txnBankAccount(String bank, String last4);

  /// Detail row label: payment method.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get txnMethod;

  /// Payment method name.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get methodUpi;

  /// Payment method name.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get methodCard;

  /// Payment method name.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get methodOther;

  /// Detail row label: where the data came from.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get txnSource;

  /// Detail row value: the data source.
  ///
  /// In en, this message translates to:
  /// **'Bank SMS, read on this phone'**
  String get txnSourceValue;

  /// Title of the payee strip for the current month.
  ///
  /// In en, this message translates to:
  /// **'{payee} this month'**
  String txnPayeeThisMonth(String payee);

  /// Title of the payee strip for an earlier month.
  ///
  /// In en, this message translates to:
  /// **'{payee} in {month}'**
  String txnPayeeInMonth(String payee, String month);

  /// Total and count of payments to the payee.
  ///
  /// In en, this message translates to:
  /// **'{amount} · {count, plural, =1{1 payment} other{{count} payments}}'**
  String txnPayeeSummary(String amount, int count);

  /// Button on the detail screen.
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get txnChangeCategory;

  /// Button on the detail screen.
  ///
  /// In en, this message translates to:
  /// **'Split this'**
  String get txnSplitThis;

  /// Title when the transaction id is unknown.
  ///
  /// In en, this message translates to:
  /// **'Transaction not found'**
  String get txnNotFoundTitle;

  /// Message when the transaction id is unknown.
  ///
  /// In en, this message translates to:
  /// **'It may have been removed from this phone.'**
  String get txnNotFoundMessage;

  /// Subtitle of a recent transaction row: payment method and time or date.
  ///
  /// In en, this message translates to:
  /// **'{method} · {when}'**
  String recentSubtitle(String method, String when);

  /// Insights tab showing spent and received together.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get insightsTabOverview;

  /// Insights tab showing money spent.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get insightsTabSpent;

  /// Insights tab showing money received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get insightsTabReceived;

  /// Insights section title on the Overview tab.
  ///
  /// In en, this message translates to:
  /// **'Spending overview'**
  String get insightsOverviewTitle;

  /// Title of the empty category chart card on Insights.
  ///
  /// In en, this message translates to:
  /// **'Categories arrive with the next update'**
  String get insightsCategoriesTitle;

  /// Message of the empty category chart card on Insights.
  ///
  /// In en, this message translates to:
  /// **'Spending by category shows here once Fincy can sort your transactions.'**
  String get insightsCategoriesMessage;

  /// Shown while the Insights totals load.
  ///
  /// In en, this message translates to:
  /// **'Adding up this month'**
  String get insightsLoading;

  /// Title of the Insights totals error state.
  ///
  /// In en, this message translates to:
  /// **'Could not add up this month'**
  String get insightsErrorTitle;

  /// Message of the Insights totals error state.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong reading the data on this phone.'**
  String get insightsErrorMessage;

  /// Title of the Budgets empty state.
  ///
  /// In en, this message translates to:
  /// **'Budgets are coming'**
  String get budgetsEmptyTitle;

  /// Message of the Budgets empty state.
  ///
  /// In en, this message translates to:
  /// **'Soon you will set a monthly limit for each category and see what is left. This arrives with the next update.'**
  String get budgetsEmptyMessage;

  /// Title of the Splits empty state.
  ///
  /// In en, this message translates to:
  /// **'No splits yet'**
  String get splitsEmptyTitle;

  /// Message of the Splits empty state.
  ///
  /// In en, this message translates to:
  /// **'Split a bill with friends and see who owes what here.'**
  String get splitsEmptyMessage;

  /// Title of the debug-only menu sheet (debug builds only).
  ///
  /// In en, this message translates to:
  /// **'Debug menu'**
  String get debugMenuTitle;

  /// Debug-only button that adds synthetic bank messages to the ledger.
  ///
  /// In en, this message translates to:
  /// **'Load sample SMS'**
  String get debugLoadSamples;

  /// Debug-only status while the sample messages are processed.
  ///
  /// In en, this message translates to:
  /// **'Loading sample messages'**
  String get debugLoading;

  /// Debug-only error shown when loading the sample messages fails.
  ///
  /// In en, this message translates to:
  /// **'Could not load the sample messages'**
  String get debugError;

  /// Heading above the counts after loading sample messages.
  ///
  /// In en, this message translates to:
  /// **'Ingest report'**
  String get debugReportTitle;

  /// Ingest report count of parsed messages.
  ///
  /// In en, this message translates to:
  /// **'Parsed'**
  String get debugReportParsed;

  /// Ingest report count of duplicate messages.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get debugReportDuplicates;

  /// Ingest report count of non-financial messages.
  ///
  /// In en, this message translates to:
  /// **'Not financial'**
  String get debugReportNonFinancial;

  /// Ingest report count of rejected messages.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get debugReportRejected;

  /// Ingest report count of messages with no template.
  ///
  /// In en, this message translates to:
  /// **'Unknown format'**
  String get debugReportUnknown;

  /// Title of the first onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Fincy'**
  String get welcomeTitle;

  /// Body of the first onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Fincy turns your bank messages into a clear picture of your money. Your messages stay on your phone.'**
  String get welcomeBody;

  /// Button on the welcome screen.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get welcomeContinue;

  /// Title of the SMS disclosure screen shown before the system permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Read bank messages on this phone'**
  String get disclosureTitle;

  /// First point of the SMS disclosure.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads bank and payment SMS on this phone to track your spending.'**
  String get disclosureReads;

  /// Second point of the SMS disclosure.
  ///
  /// In en, this message translates to:
  /// **'It ignores personal messages and one-time passwords (OTPs).'**
  String get disclosureIgnores;

  /// Third point of the SMS disclosure.
  ///
  /// In en, this message translates to:
  /// **'The text of your messages never leaves your phone.'**
  String get disclosureStays;

  /// Fourth point of the SMS disclosure: what can leave the phone.
  ///
  /// In en, this message translates to:
  /// **'Transaction details, never message text, may later leave your phone for sync and backup. A category for a UPI ID is shared only if you opt in.'**
  String get disclosureLeaves;

  /// The button that starts the system SMS permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Allow SMS access'**
  String get disclosureAllow;

  /// Button that skips SMS access and opens Home.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get disclosureNotNow;

  /// Shown after the user declines the system prompt.
  ///
  /// In en, this message translates to:
  /// **'SMS access was not granted. You can try again, or continue without it.'**
  String get disclosureDeclined;

  /// Shown when the permission can only be granted in system settings.
  ///
  /// In en, this message translates to:
  /// **'Android will not show the prompt again. Open settings to allow SMS access.'**
  String get disclosurePermanent;

  /// Button that opens the app settings in Android.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get disclosureOpenSettings;

  /// Shown when the permission request failed.
  ///
  /// In en, this message translates to:
  /// **'Could not ask for SMS access. Try again.'**
  String get disclosureFailed;

  /// Title of the import screen while it runs.
  ///
  /// In en, this message translates to:
  /// **'Reading your messages'**
  String get importTitleRunning;

  /// Title of the import screen when it is done.
  ///
  /// In en, this message translates to:
  /// **'Import finished'**
  String get importTitleDone;

  /// Import progress. Counts are grouped, for example 4,120.
  ///
  /// In en, this message translates to:
  /// **'Checked {scanned, plural, =1{1 message} other{{scanned} messages}} · Found {parsed, plural, =1{1 payment} other{{parsed} payments}}'**
  String importProgress(int scanned, int parsed);

  /// Hint on the import screen while it runs.
  ///
  /// In en, this message translates to:
  /// **'You can leave this screen. The import keeps running while Fincy is open.'**
  String get importHint;

  /// Button on the import screen that opens Home.
  ///
  /// In en, this message translates to:
  /// **'Continue to Home'**
  String get importContinue;

  /// Title of the import screen after an error.
  ///
  /// In en, this message translates to:
  /// **'Import stopped'**
  String get importFailedTitle;

  /// Message of the import screen after an error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while reading your messages. What was saved is kept, and Fincy tries again next time you open it.'**
  String get importFailedMessage;

  /// Retry button of the import screen.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get importRetry;

  /// Title of the import screen when the permission is missing.
  ///
  /// In en, this message translates to:
  /// **'SMS access is off'**
  String get importPermissionTitle;

  /// Message of the import screen when the permission is missing.
  ///
  /// In en, this message translates to:
  /// **'Fincy cannot read your bank messages without SMS access. What was already imported is kept.'**
  String get importPermissionMessage;

  /// Title of the screen shown when the app fails to open its data at launch.
  ///
  /// In en, this message translates to:
  /// **'Fincy could not start'**
  String get startupErrorTitle;

  /// Message of the launch failure screen. Never shows the error text.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while opening your data. Your saved data is not deleted.'**
  String get startupErrorMessage;

  /// Button on the launch failure screen that starts the app again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get startupErrorRetry;

  /// Title of the launch failure screen when the phone's secure storage did not give up the data key.
  ///
  /// In en, this message translates to:
  /// **'Fincy can\'t unlock your data'**
  String get startupKeyErrorTitle;

  /// Message of the launch failure screen for a secure storage failure. Never shows the error text.
  ///
  /// In en, this message translates to:
  /// **'Your phone\'s secure storage didn\'t respond. Unlock your phone, then try again. Your saved data is not deleted.'**
  String get startupKeyErrorMessage;

  /// Secondary button on the launch failure screen, and the confirm button of its dialog, that replaces the ledger with an empty one.
  ///
  /// In en, this message translates to:
  /// **'Start fresh'**
  String get startupStartFresh;

  /// Title of the dialog that confirms starting over with an empty ledger.
  ///
  /// In en, this message translates to:
  /// **'Start fresh?'**
  String get startFreshConfirmTitle;

  /// Message of the dialog that confirms starting over with an empty ledger.
  ///
  /// In en, this message translates to:
  /// **'Fincy will start with an empty ledger. Your current data can\'t be opened again. Transactions from SMS are imported again where your phone allows it.'**
  String get startFreshConfirmMessage;

  /// Button on a locked card that opens the Premium offer.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Premium'**
  String get lockedUnlock;

  /// Button that closes a confirm dialog without doing anything.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Splits: New split
  ///
  /// In en, this message translates to:
  /// **'New split'**
  String get splitsAdd;

  /// Splits: Back
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get splitsBack;

  /// Splits: Loading your splits
  ///
  /// In en, this message translates to:
  /// **'Loading your splits'**
  String get splitsLoading;

  /// Splits: Could not load your splits
  ///
  /// In en, this message translates to:
  /// **'Could not load your splits'**
  String get splitsErrorTitle;

  /// Splits: Check your connection and try again.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get splitsErrorMessage;

  /// Splits: Try again
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get splitsErrorRetry;

  /// Splits: Split a bill
  ///
  /// In en, this message translates to:
  /// **'Split a bill'**
  String get splitsEmptyAction;

  /// Splits: You get back
  ///
  /// In en, this message translates to:
  /// **'You get back'**
  String get splitsGetBack;

  /// Splits: You owe
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get splitsYouOwe;

  /// Splits: Groups
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get splitsGroups;

  /// Splits: People
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get splitsPeople;

  /// Splits: {count, plural, =1{1 person} other{{count} people}}
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String splitsMembersCount(int count);

  /// Splits: Settled
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get splitsSettled;

  /// Splits: Owes you
  ///
  /// In en, this message translates to:
  /// **'Owes you'**
  String get splitsOwesYou;

  /// Splits: You owe
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get splitsYouOweThem;

  /// Splits: Not on Fincy yet
  ///
  /// In en, this message translates to:
  /// **'Not on Fincy yet'**
  String get splitsNotOnFincy;

  /// Splits: Members
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get splitsMembers;

  /// Splits: Expenses
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get splitsExpenses;

  /// Splits: Settled up
  ///
  /// In en, this message translates to:
  /// **'Settled up'**
  String get splitsSettledUp;

  /// Splits: All settled
  ///
  /// In en, this message translates to:
  /// **'All settled'**
  String get splitsAllSettled;

  /// Splits: You paid · {date}
  ///
  /// In en, this message translates to:
  /// **'You paid · {date}'**
  String splitsYouPaid(String date);

  /// Splits: {name} paid · {date}
  ///
  /// In en, this message translates to:
  /// **'{name} paid · {date}'**
  String splitsPaidBy(String name, String date);

  /// Splits: Shared expense
  ///
  /// In en, this message translates to:
  /// **'Shared expense'**
  String get splitsExpenseFallback;

  /// Splits: No expenses in this group yet.
  ///
  /// In en, this message translates to:
  /// **'No expenses in this group yet.'**
  String get splitsNoExpenses;

  /// Splits: Split a bill
  ///
  /// In en, this message translates to:
  /// **'Split a bill'**
  String get splitsGroupSplit;

  /// Splits: Not found
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get splitsNotFoundTitle;

  /// Splits: This group or person is not available any more.
  ///
  /// In en, this message translates to:
  /// **'This group or person is not available any more.'**
  String get splitsNotFoundMessage;

  /// Splits: Balance
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get splitsBalanceTitle;

  /// Splits: {name} owes you {amount}
  ///
  /// In en, this message translates to:
  /// **'{name} owes you {amount}'**
  String splitsOwesYouAmount(String name, String amount);

  /// Splits: You owe {name} {amount}
  ///
  /// In en, this message translates to:
  /// **'You owe {name} {amount}'**
  String splitsYouOweAmount(String name, String amount);

  /// Splits: Settle up
  ///
  /// In en, this message translates to:
  /// **'Settle up'**
  String get splitsSettleUp;

  /// Splits: History
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get splitsHistory;

  /// Splits: Not on Fincy yet · {phone}
  ///
  /// In en, this message translates to:
  /// **'Not on Fincy yet · {phone}'**
  String splitsPendingPhone(String phone);

  /// Splits: You are settled up with {name}.
  ///
  /// In en, this message translates to:
  /// **'You are settled up with {name}.'**
  String splitsSettledWith(String name);

  /// Splits: Settle up with {name}
  ///
  /// In en, this message translates to:
  /// **'Settle up with {name}'**
  String splitsSettleTitle(String name);

  /// Splits: Receiving
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get splitsReceiving;

  /// Splits: Paying
  ///
  /// In en, this message translates to:
  /// **'Paying'**
  String get splitsPaying;

  /// Splits: Amount
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get splitsAmount;

  /// Splits: Record a payment I received
  ///
  /// In en, this message translates to:
  /// **'Record a payment I received'**
  String get splitsRecordReceived;

  /// Splits: Pay with UPI
  ///
  /// In en, this message translates to:
  /// **'Pay via UPI'**
  String get splitsPayUpi;

  /// Splits: I already paid
  ///
  /// In en, this message translates to:
  /// **'Record a payment'**
  String get splitsRecordPaid;

  /// Splits: Their UPI ID (optional)
  ///
  /// In en, this message translates to:
  /// **'Their UPI ID'**
  String get splitsUpiId;

  /// Splits: No UPI app found. Pay another way, then tap "I already paid"
  ///
  /// In en, this message translates to:
  /// **'No UPI app found. Pay another way, then tap \"Record a payment\".'**
  String get splitsNoUpiApp;

  /// Splits: Enter an amount above zero.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount above zero.'**
  String get splitsAmountInvalid;

  /// Splits: Could not record this. Try again.
  ///
  /// In en, this message translates to:
  /// **'Could not record this. Try again.'**
  String get splitsSettleFailed;

  /// Splits: Fincy settle up
  ///
  /// In en, this message translates to:
  /// **'Fincy settle up'**
  String get splitsUpiNote;

  /// Splits: Split the bill
  ///
  /// In en, this message translates to:
  /// **'Split the bill'**
  String get splitsNewTitle;

  /// Splits: Amount (₹)
  ///
  /// In en, this message translates to:
  /// **'Amount (₹)'**
  String get splitsAmountLabel;

  /// Splits: What was it for?
  ///
  /// In en, this message translates to:
  /// **'What was it for?'**
  String get splitsNoteLabel;

  /// Splits: Groups
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get splitsPickGroup;

  /// Splits: People
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get splitsPickPeople;

  /// Splits: Add someone not on Fincy
  ///
  /// In en, this message translates to:
  /// **'Add someone not on Fincy'**
  String get splitsAddPerson;

  /// Splits: Name
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get splitsNameLabel;

  /// Splits: Phone number
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get splitsPhoneLabel;

  /// Splits: Add
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get splitsPersonSave;

  /// Splits: Enter a name and a phone number.
  ///
  /// In en, this message translates to:
  /// **'Enter a name and a phone number.'**
  String get splitsPersonInvalid;

  /// Splits: Their number stays on this phone.
  ///
  /// In en, this message translates to:
  /// **'Their number stays on this phone.'**
  String get splitsPhoneLocal;

  /// Splits: Equally
  ///
  /// In en, this message translates to:
  /// **'Equally'**
  String get splitsEqually;

  /// Splits: Custom
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get splitsCustom;

  /// Splits: You
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get splitsYou;

  /// Splits: Paid the bill
  ///
  /// In en, this message translates to:
  /// **'Paid the bill'**
  String get splitsPaidTheBill;

  /// Splits: Will owe you
  ///
  /// In en, this message translates to:
  /// **'Will owe you'**
  String get splitsWillOweYou;

  /// Splits: Save split
  ///
  /// In en, this message translates to:
  /// **'Save split'**
  String get splitsSave;

  /// Splits: The shares must add up to {total}.
  ///
  /// In en, this message translates to:
  /// **'The shares must add up to {total}.'**
  String splitsCustomMismatch(String total);

  /// Splits: Could not save the split. Try again.
  ///
  /// In en, this message translates to:
  /// **'Could not save the split. Try again.'**
  String get splitsSaveFailed;

  /// Splits: Pick at least one person to split with.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one person to split with.'**
  String get splitsNeedPeople;

  /// Splits: Enter the bill amount first.
  ///
  /// In en, this message translates to:
  /// **'Enter the bill amount first.'**
  String get splitsNeedAmount;

  /// Splits: Share of {name}
  ///
  /// In en, this message translates to:
  /// **'Share of {name}'**
  String splitsShareLabel(String name);

  /// Splits: One moment
  ///
  /// In en, this message translates to:
  /// **'One moment'**
  String get splitsWaitTitle;

  /// Splits: Free plan: 3 splits a day without waiting
  ///
  /// In en, this message translates to:
  /// **'Free plan: 3 splits a day without waiting'**
  String get splitsWaitBody;

  /// Splits: seconds to go
  ///
  /// In en, this message translates to:
  /// **'seconds to go'**
  String get splitsWaitSeconds;

  /// Splits: {seconds, plural, =1{1 second to go} other{{seconds} seconds
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, =1{1 second to go} other{{seconds} seconds to go}}'**
  String splitsWaitSemantics(int seconds);

  /// Splits: Getting your place in the queue
  ///
  /// In en, this message translates to:
  /// **'Getting your place in the queue'**
  String get splitsWaitLoading;

  /// Splits: Could not start the countdown
  ///
  /// In en, this message translates to:
  /// **'Could not start the countdown'**
  String get splitsWaitErrorTitle;

  /// Splits: Go unlimited
  ///
  /// In en, this message translates to:
  /// **'Go unlimited'**
  String get splitsGoUnlimited;

  /// Splits: You've used today's free splits
  ///
  /// In en, this message translates to:
  /// **'You\'ve used today\'s free splits'**
  String get splitsLimitTitle;

  /// Splits: Free plan includes 3 splits a day, and 2 more after a short
  ///
  /// In en, this message translates to:
  /// **'Free plan includes 3 splits a day, and 2 more after a short wait. Come back tomorrow, or go unlimited.'**
  String get splitsLimitBody;

  /// Splits: 3 free
  ///
  /// In en, this message translates to:
  /// **'3 free'**
  String get splitsLimitFree;

  /// Splits: 2 after a wait
  ///
  /// In en, this message translates to:
  /// **'2 after a wait'**
  String get splitsLimitWait;

  /// Splits: Not now
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get splitsNotNow;

  /// Splits: More
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get splitsMoreTitle;

  /// Splits: More
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get splitsMoreLabel;

  /// Splits: Enter their UPI ID, like name@bank, to pay in your UPI app.
  ///
  /// In en, this message translates to:
  /// **'Enter their UPI ID, like name@bank, to pay in your UPI app.'**
  String get splitsUpiHint;

  /// Splits: Did you pay {amount} to {name}?
  ///
  /// In en, this message translates to:
  /// **'Did you pay {amount} to {name}?'**
  String splitsPaidConfirmTitle(String amount, String name);

  /// Splits: Yes, I paid
  ///
  /// In en, this message translates to:
  /// **'Yes, I paid'**
  String get splitsPaidYes;

  /// Splits: No, not yet
  ///
  /// In en, this message translates to:
  /// **'No, not yet'**
  String get splitsPaidNo;

  /// Splits: New group
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get splitsNewGroup;

  /// Splits: Group name
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get splitsGroupName;

  /// Splits: Give the group a name.
  ///
  /// In en, this message translates to:
  /// **'Give the group a name.'**
  String get splitsGroupNameInvalid;

  /// Splits: Add people
  ///
  /// In en, this message translates to:
  /// **'Add people'**
  String get splitsGroupMembers;

  /// Splits: Create group
  ///
  /// In en, this message translates to:
  /// **'Create group'**
  String get splitsGroupCreate;

  /// Splits: Could not create the group. Try again.
  ///
  /// In en, this message translates to:
  /// **'Could not create the group. Try again.'**
  String get splitsGroupFailed;

  /// Splits: Only you for now. People who join Fincy later can be added.
  ///
  /// In en, this message translates to:
  /// **'Only you for now. People who join Fincy later can be added.'**
  String get splitsGroupOnlyYou;

  /// Splits: Choose a category
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get splitsCategoryTitle;

  /// Name of the food spending category.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get categoryFood;

  /// Name of the groceries spending category.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get categoryGroceries;

  /// Name of the transport spending category.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get categoryTransport;

  /// Name of the fuel spending category.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get categoryFuel;

  /// Name of the shopping spending category.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get categoryShopping;

  /// Name of the rent spending category.
  ///
  /// In en, this message translates to:
  /// **'Rent'**
  String get categoryRent;

  /// Name of the utilities spending category.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get categoryUtilities;

  /// Name of the subscriptions spending category.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get categorySubscriptions;

  /// Name of the entertainment spending category.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get categoryEntertainment;

  /// Name of the travel spending category.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get categoryTravel;

  /// Name of the personal transfer spending category.
  ///
  /// In en, this message translates to:
  /// **'Personal transfer'**
  String get categoryPersonalTransfer;

  /// Name of the other spending category.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// Why Change category is off: the payment has neither a UPI ID nor a payee.
  ///
  /// In en, this message translates to:
  /// **'There is no payee to remember a category for on this payment.'**
  String get txnNoCategoryRule;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
