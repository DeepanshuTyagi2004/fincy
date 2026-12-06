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

  /// Sign-in tagline, first line.
  ///
  /// In en, this message translates to:
  /// **'Know where your money goes.'**
  String get signInTagline1;

  /// Sign-in tagline, second line.
  ///
  /// In en, this message translates to:
  /// **'Split it without the maths.'**
  String get signInTagline2;

  /// Truecaller one-tap button.
  ///
  /// In en, this message translates to:
  /// **'Continue with Truecaller'**
  String get signInTruecaller;

  /// Phone field hint on sign-in.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get signInPhoneHint;

  /// Phone field accessibility label.
  ///
  /// In en, this message translates to:
  /// **'Mobile number, 10 digits'**
  String get signInPhoneLabel;

  /// Button that sends the sign-in code.
  ///
  /// In en, this message translates to:
  /// **'Get OTP'**
  String get signInGetOtp;

  /// Divider between phone and social sign-in.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get signInOr;

  /// Google sign-in button.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get signInGoogle;

  /// Apple sign-in button (iPhone only).
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get signInApple;

  /// Legal line under the sign-in buttons.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to the Terms and Privacy Policy.'**
  String get signInTerms;

  /// Spoken while a sign-in request runs.
  ///
  /// In en, this message translates to:
  /// **'Signing in'**
  String get signInBusy;

  /// Sign-in error: phone number not valid.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile number.'**
  String get signInErrorInvalidPhone;

  /// Sign-in error: network.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get signInErrorNetwork;

  /// Sign-in error: provider not configured.
  ///
  /// In en, this message translates to:
  /// **'This sign-in method is not available on this build.'**
  String get signInErrorUnavailable;

  /// Sign-in error: generic.
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not work. Try again.'**
  String get signInErrorFailed;

  /// Sign-in error: rate limited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes and try again.'**
  String get signInErrorTooMany;

  /// OTP error: wrong code.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Check it and try again.'**
  String get signInErrorInvalidCode;

  /// Title of the OTP screen.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get otpTitle;

  /// OTP screen: where the code went.
  ///
  /// In en, this message translates to:
  /// **'Sent to {phone}'**
  String otpSentTo(String phone);

  /// OTP screen: Android auto-read note.
  ///
  /// In en, this message translates to:
  /// **'Reading the code from SMS'**
  String get otpAutoRead;

  /// OTP screen: resend countdown.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {time}'**
  String otpResendIn(String time);

  /// OTP screen: resend button.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get otpResend;

  /// OTP screen: go back to the phone field.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get otpChangeNumber;

  /// OTP screen: confirm button.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get otpVerify;

  /// OTP field accessibility label.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get otpFieldLabel;

  /// Title of the name step.
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get nameTitle;

  /// Body of the name step.
  ///
  /// In en, this message translates to:
  /// **'This is how friends see you in splits.'**
  String get nameBody;

  /// Name field hint and label.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get nameField;

  /// Name step button.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get nameContinue;

  /// Name step skip button.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get nameSkip;

  /// Name step error.
  ///
  /// In en, this message translates to:
  /// **'Could not save your name. Try again, or skip for now.'**
  String get nameSaveFailed;

  /// Swipes: next page.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get swipesNext;

  /// Swipes: skip all.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get swipesSkip;

  /// Swipes: last page button.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get swipesDone;

  /// Swipes page 1 title.
  ///
  /// In en, this message translates to:
  /// **'Tracks itself'**
  String get swipesTitle1;

  /// Swipes page 1 body.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads your bank SMS on this phone and sorts every payment. No typing, no spreadsheets.'**
  String get swipesBody1;

  /// Swipes page 2 title.
  ///
  /// In en, this message translates to:
  /// **'Splits without typing'**
  String get swipesTitle2;

  /// Swipes page 2 body.
  ///
  /// In en, this message translates to:
  /// **'Pick a payment and your friends. Fincy does the maths.'**
  String get swipesBody2;

  /// Swipes page 3 title.
  ///
  /// In en, this message translates to:
  /// **'Private by design'**
  String get swipesTitle3;

  /// Swipes page 3 body.
  ///
  /// In en, this message translates to:
  /// **'Your messages are read on your phone. Their text never leaves it.'**
  String get swipesBody3;

  /// Swipes page indicator, spoken.
  ///
  /// In en, this message translates to:
  /// **'Page {n} of {total}'**
  String swipesPage(int n, int total);

  /// iPhone Shortcuts step title.
  ///
  /// In en, this message translates to:
  /// **'Set up Shortcuts'**
  String get shortcutsTitle;

  /// iPhone Shortcuts step body.
  ///
  /// In en, this message translates to:
  /// **'iPhone has no SMS access, so a Shortcut hands each bank message to Fincy. Three steps.'**
  String get shortcutsBody;

  /// Shortcuts step 1 title.
  ///
  /// In en, this message translates to:
  /// **'Add the shortcut'**
  String get shortcutsStep1;

  /// Shortcuts step 1 body.
  ///
  /// In en, this message translates to:
  /// **'Tap Add to Shortcuts, then Add Shortcut.'**
  String get shortcutsStep1Body;

  /// Shortcuts step 2 title.
  ///
  /// In en, this message translates to:
  /// **'Turn it on'**
  String get shortcutsStep2;

  /// Shortcuts step 2 body.
  ///
  /// In en, this message translates to:
  /// **'Tap Open Automation and switch the automation on.'**
  String get shortcutsStep2Body;

  /// Shortcuts step 3 title.
  ///
  /// In en, this message translates to:
  /// **'Allow it once'**
  String get shortcutsStep3;

  /// Shortcuts step 3 body.
  ///
  /// In en, this message translates to:
  /// **'Tap Allow the first time it runs.'**
  String get shortcutsStep3Body;

  /// Shortcuts step button.
  ///
  /// In en, this message translates to:
  /// **'I have set it up'**
  String get shortcutsDone;

  /// Shortcuts step skip.
  ///
  /// In en, this message translates to:
  /// **'Set up later'**
  String get shortcutsLater;

  /// Notifications step title.
  ///
  /// In en, this message translates to:
  /// **'Stay in the loop'**
  String get notifTitle;

  /// Notifications step body.
  ///
  /// In en, this message translates to:
  /// **'Fincy can nudge you at the right moment. You choose which, any time in Settings.'**
  String get notifBody;

  /// Notifications point 1 title.
  ///
  /// In en, this message translates to:
  /// **'Split prompts'**
  String get notifSplit;

  /// Notifications point 1 body.
  ///
  /// In en, this message translates to:
  /// **'When a payment looks like one you share.'**
  String get notifSplitBody;

  /// Notifications point 2 title.
  ///
  /// In en, this message translates to:
  /// **'Unusual spending'**
  String get notifUnusual;

  /// Notifications point 2 body.
  ///
  /// In en, this message translates to:
  /// **'A heads up before a bill surprises you.'**
  String get notifUnusualBody;

  /// Notifications step allow button.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get notifAllow;

  /// Notifications step skip.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notifNotNow;

  /// Import step: button that ends the first run.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get importFlowDone;

  /// Lock screen title.
  ///
  /// In en, this message translates to:
  /// **'Unlock Fincy'**
  String get lockTitle;

  /// Lock screen body.
  ///
  /// In en, this message translates to:
  /// **'Use your fingerprint, face or phone PIN to continue.'**
  String get lockBody;

  /// Lock screen unlock button.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get lockButton;

  /// Lock screen alternative.
  ///
  /// In en, this message translates to:
  /// **'Use phone PIN instead'**
  String get lockUsePin;

  /// Lock screen: authentication failed.
  ///
  /// In en, this message translates to:
  /// **'Could not unlock. Try again.'**
  String get lockFailed;

  /// Lock screen chip.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get lockChipLocked;

  /// Lock screen chip.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get lockChipPhone;

  /// Lock screen chip.
  ///
  /// In en, this message translates to:
  /// **'Amounts hidden'**
  String get lockChipHidden;

  /// Reason text shown in the system unlock prompt.
  ///
  /// In en, this message translates to:
  /// **'Unlock Fincy'**
  String get lockReason;

  /// Sign-in error: identity belongs to a different account (409).
  ///
  /// In en, this message translates to:
  /// **'This sign-in is already linked to another Fincy account. Use the method you first signed up with.'**
  String get signInErrorConflict;

  /// Sign-in error: provider unavailable (503).
  ///
  /// In en, this message translates to:
  /// **'This sign-in method is not working right now. Try again later or use another method.'**
  String get signInErrorProvider;

  /// Lock screen: the phone cannot check the owner.
  ///
  /// In en, this message translates to:
  /// **'This phone has no screen lock or biometric set up. Set one in your phone settings, then try again.'**
  String get lockUnavailable;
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
