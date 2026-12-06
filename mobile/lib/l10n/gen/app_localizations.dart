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
  /// **'Splits are coming'**
  String get splitsEmptyTitle;

  /// Message of the Splits empty state.
  ///
  /// In en, this message translates to:
  /// **'Soon you will share an expense with friends and see who owes what. This arrives with the next update.'**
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

  /// Title of the Premium paywall screen.
  ///
  /// In en, this message translates to:
  /// **'Fincy Premium'**
  String get paywallTitle;

  /// Spoken label of the back button on the Premium, Trends and Recurring screens.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get paywallBack;

  /// Yearly plan name with its price and saving.
  ///
  /// In en, this message translates to:
  /// **'Yearly {price} · Save 33%'**
  String paywallYearly(String price);

  /// Yearly plan billing note.
  ///
  /// In en, this message translates to:
  /// **'Billed once a year'**
  String get paywallYearlyNote;

  /// Monthly plan name with its price.
  ///
  /// In en, this message translates to:
  /// **'Monthly {price}'**
  String paywallMonthly(String price);

  /// Monthly plan billing note.
  ///
  /// In en, this message translates to:
  /// **'Billed every month'**
  String get paywallMonthlyNote;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'History beyond 3 months'**
  String get paywallFeatureHistory;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Trends, cash flow and year view'**
  String get paywallFeatureTrends;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Per-category budgets and savings goals'**
  String get paywallFeatureBudgets;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Recurring and subscription detection'**
  String get paywallFeatureRecurring;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Unusual-spend alerts'**
  String get paywallFeatureAlerts;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Unlimited splits'**
  String get paywallFeatureSplits;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Custom categories'**
  String get paywallFeatureCategories;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'CSV and PDF export'**
  String get paywallFeatureExport;

  /// Main button of the paywall.
  ///
  /// In en, this message translates to:
  /// **'Start 7-day free trial'**
  String get paywallStartTrial;

  /// Text button that asks the store for earlier purchases.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get paywallRestore;

  /// Small print under the plans.
  ///
  /// In en, this message translates to:
  /// **'Cancel anytime in your store account.'**
  String get paywallFootnote;

  /// Shown when the store is unavailable.
  ///
  /// In en, this message translates to:
  /// **'The store did not give prices. Standard prices are shown.'**
  String get paywallFallbackNote;

  /// Status while a purchase is pending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the store.'**
  String get paywallPending;

  /// Status while the backend checks a purchase.
  ///
  /// In en, this message translates to:
  /// **'Confirming your purchase.'**
  String get paywallVerifying;

  /// Status after a purchase was accepted.
  ///
  /// In en, this message translates to:
  /// **'Premium is on.'**
  String get paywallSuccess;

  /// Status after the user cancelled.
  ///
  /// In en, this message translates to:
  /// **'Purchase cancelled. You were not charged.'**
  String get paywallCancelled;

  /// Status after a purchase failed.
  ///
  /// In en, this message translates to:
  /// **'The purchase did not go through. Try again, or restore purchases.'**
  String get paywallError;

  /// Status when the backend refuses a purchase held by another user.
  ///
  /// In en, this message translates to:
  /// **'This purchase belongs to another Fincy account.'**
  String get paywallOwned;

  /// Button that closes the paywall after a successful purchase.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get paywallDone;

  /// Text action on Insights that opens Trends (Premium).
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get insightsViewAll;

  /// Title of the Trends screen.
  ///
  /// In en, this message translates to:
  /// **'Trends'**
  String get trendsTitle;

  /// Locked card title.
  ///
  /// In en, this message translates to:
  /// **'Trends are on Premium'**
  String get trendsLockedTitle;

  /// Locked card benefit on Trends.
  ///
  /// In en, this message translates to:
  /// **'See a year of spending and your cash flow month by month.'**
  String get trendsLockedBenefit;

  /// Caption in the middle of the Trends rings.
  ///
  /// In en, this message translates to:
  /// **'Spent in the last 12 months'**
  String get trendsSpentInYear;

  /// Title of the monthly bar card.
  ///
  /// In en, this message translates to:
  /// **'Spent each month'**
  String get trendsEachMonth;

  /// Spoken label of the monthly dot chart.
  ///
  /// In en, this message translates to:
  /// **'Spent each month for the last 12 months'**
  String get trendsBarsLabel;

  /// Title of the cash flow card.
  ///
  /// In en, this message translates to:
  /// **'Cash flow in {month}'**
  String trendsCashFlow(String month);

  /// Cash flow row.
  ///
  /// In en, this message translates to:
  /// **'Money in'**
  String get trendsMoneyIn;

  /// Cash flow row.
  ///
  /// In en, this message translates to:
  /// **'Money out'**
  String get trendsMoneyOut;

  /// Cash flow row.
  ///
  /// In en, this message translates to:
  /// **'Left over'**
  String get trendsLeftOver;

  /// Loading message on Trends.
  ///
  /// In en, this message translates to:
  /// **'Loading your trends'**
  String get trendsLoading;

  /// Error title on Trends.
  ///
  /// In en, this message translates to:
  /// **'Could not load trends'**
  String get trendsErrorTitle;

  /// Error message on Trends.
  ///
  /// In en, this message translates to:
  /// **'Your payments are safe. Try again in a moment.'**
  String get trendsErrorMessage;

  /// Title of the Recurring screen.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get recurringTitle;

  /// Locked card title.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments are on Premium'**
  String get recurringLockedTitle;

  /// Locked card benefit on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Fincy spots subscriptions and tells you what renews next.'**
  String get recurringLockedBenefit;

  /// Caption above the monthly total on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get recurringEveryMonth;

  /// Count under the monthly total.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 subscription found} other{{count} subscriptions found}}'**
  String recurringFound(int count);

  /// Row subtitle: when the payment is expected.
  ///
  /// In en, this message translates to:
  /// **'Next {date}'**
  String recurringNext(String date);

  /// Empty state title on Recurring.
  ///
  /// In en, this message translates to:
  /// **'No recurring payments yet'**
  String get recurringEmptyTitle;

  /// Empty state message on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Fincy needs the same payment in 3 different months to spot it.'**
  String get recurringEmptyMessage;

  /// Loading message on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Looking for recurring payments'**
  String get recurringLoading;

  /// Error title on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Could not load recurring payments'**
  String get recurringErrorTitle;

  /// Error message on Recurring.
  ///
  /// In en, this message translates to:
  /// **'Your payments are safe. Try again in a moment.'**
  String get recurringErrorMessage;

  /// Status when the backend says the purchase carries no Fincy user id.
  ///
  /// In en, this message translates to:
  /// **'The store did not link this purchase to your Fincy account. You have not lost it: contact support and we will sort it out.'**
  String get paywallAccountLinkMissing;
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
