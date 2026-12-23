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

  /// No description provided for @linkedMemberWhen.
  ///
  /// In en, this message translates to:
  /// **'{direction}, {date}, {time}'**
  String linkedMemberWhen(String direction, String date, String time);

  /// No description provided for @addOpenPad.
  ///
  /// In en, this message translates to:
  /// **'Number pad'**
  String get addOpenPad;

  /// No description provided for @catSheetOrElse.
  ///
  /// In en, this message translates to:
  /// **'Or something else'**
  String get catSheetOrElse;

  /// No description provided for @catSheetSplitInstead.
  ///
  /// In en, this message translates to:
  /// **'Split instead'**
  String get catSheetSplitInstead;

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

  /// Screen reader label of a recent payment chip. The amount is formatted, for example ₹250.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {amount}'**
  String chooserRecentLabel(String payee, String amount);

  /// Title of the transaction detail screen.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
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
  /// **'Nothing spent yet'**
  String get homeEmptyTitle;

  /// Message of the Home empty state on Android.
  ///
  /// In en, this message translates to:
  /// **'Your next payment shows up here by itself. You can also add one.'**
  String get homeEmptyMessage;

  /// Action in the Home empty section that opens the add-expense flow.
  ///
  /// In en, this message translates to:
  /// **'Add a payment'**
  String get homeEmptyAdd;

  /// Message of the Home empty state on iPhone.
  ///
  /// In en, this message translates to:
  /// **'Add a payment by hand, link Gmail or import a bank statement to start.'**
  String get homeEmptyIos;

  /// Title of the Home state when SMS access is missing.
  ///
  /// In en, this message translates to:
  /// **'Let Fincy read bank messages'**
  String get homePermissionTitle;

  /// Message of the Home state when SMS access is missing.
  ///
  /// In en, this message translates to:
  /// **'They stay on this phone. Without them you add payments by hand.'**
  String get homePermissionMessage;

  /// Button that starts the SMS access flow.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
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
  /// **'{percent}% less than the same days of {month}'**
  String heroLess(int percent, String month);

  /// Hero pill: spending rose against last month.
  ///
  /// In en, this message translates to:
  /// **'{percent}% more than the same days of {month}'**
  String heroMore(int percent, String month);

  /// Hero pill: spending equals last month.
  ///
  /// In en, this message translates to:
  /// **'Level with the same days of {month}'**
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

  /// Title of the recent transactions list.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentTitle;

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

  /// Short source label on the compact payment card: the data came from a bank SMS.
  ///
  /// In en, this message translates to:
  /// **'Bank SMS'**
  String get txnSourceShort;

  /// Compact payment card: bank, last four digits and payment method in one value.
  ///
  /// In en, this message translates to:
  /// **'{bank} ••{last4} · {method}'**
  String txnBankAccountMethod(String bank, String last4, String method);

  /// Compact payment card: bank and payment method when the account digits are unknown.
  ///
  /// In en, this message translates to:
  /// **'{bank} · {method}'**
  String txnBankMethod(String bank, String method);

  /// Detail row value: the payment was read from a bank email.
  ///
  /// In en, this message translates to:
  /// **'Bank email (Gmail)'**
  String get txnSourceEmail;

  /// Detail row value: the payment was read from a payment app notification.
  ///
  /// In en, this message translates to:
  /// **'Payment app notification'**
  String get txnSourceNotification;

  /// Detail row value: the payment was seen in an SMS and an email.
  ///
  /// In en, this message translates to:
  /// **'Bank SMS and email'**
  String get txnSourceSmsEmail;

  /// Detail row value: the payment was seen in an SMS and a payment app notification.
  ///
  /// In en, this message translates to:
  /// **'Bank SMS and app notification'**
  String get txnSourceSmsNotification;

  /// Detail row value: the payment was seen in an email and a payment app notification.
  ///
  /// In en, this message translates to:
  /// **'Bank email and app notification'**
  String get txnSourceEmailNotification;

  /// Detail row value: the payment was seen in an SMS, an email and a payment app notification.
  ///
  /// In en, this message translates to:
  /// **'Bank SMS, email and app notification'**
  String get txnSourceAll;

  /// Payee label of a credit that came from the user's own other account.
  ///
  /// In en, this message translates to:
  /// **'From your {bank} account ••{last4}'**
  String payeeFromAccount(String bank, String last4);

  /// Same, when the other account's last four digits are unknown.
  ///
  /// In en, this message translates to:
  /// **'From your {bank} account'**
  String payeeFromAccountNoDigits(String bank);

  /// Payee label of a debit that went to the user's own other account.
  ///
  /// In en, this message translates to:
  /// **'To your {bank} account ••{last4}'**
  String payeeToAccount(String bank, String last4);

  /// Same, when the other account's last four digits are unknown.
  ///
  /// In en, this message translates to:
  /// **'To your {bank} account'**
  String payeeToAccountNoDigits(String bank);

  /// Payee label of a credit card bill payment with no payee named.
  ///
  /// In en, this message translates to:
  /// **'{bank} credit card bill'**
  String payeeCardBill(String bank);

  /// Payee label when only the method and bank are known.
  ///
  /// In en, this message translates to:
  /// **'UPI payment · {bank}'**
  String payeeMethodUpi(String bank);

  /// Payee label when only the method and bank are known.
  ///
  /// In en, this message translates to:
  /// **'Card payment · {bank}'**
  String payeeMethodCard(String bank);

  /// Payee label when only the bank is known.
  ///
  /// In en, this message translates to:
  /// **'Payment · {bank}'**
  String payeeMethodOther(String bank);

  /// Transaction detail button that opens the message the payment was read from.
  ///
  /// In en, this message translates to:
  /// **'View original SMS'**
  String get smsViewOriginal;

  /// Title of the sheet showing the original message.
  ///
  /// In en, this message translates to:
  /// **'Original SMS'**
  String get smsSheetTitle;

  /// Sheet label: who sent the message.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get smsSender;

  /// Sheet label: when the message arrived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get smsReceived;

  /// Shown when the message was deleted or cannot be read.
  ///
  /// In en, this message translates to:
  /// **'This SMS is no longer on your phone'**
  String get smsGone;

  /// Privacy note under the original message.
  ///
  /// In en, this message translates to:
  /// **'Read from your phone just now. Fincy doesn\'t keep a copy.'**
  String get smsNote;

  /// Title of the payee strip for the current month.
  ///
  /// In en, this message translates to:
  /// **'To {payee} this month'**
  String txnPayeeThisMonth(String payee);

  /// Title of the card summing this month's payments received from one payer.
  ///
  /// In en, this message translates to:
  /// **'From {payee} this month'**
  String txnPayerThisMonth(String payee);

  /// Title of the payee strip for an earlier month.
  ///
  /// In en, this message translates to:
  /// **'To {payee} in {month}'**
  String txnPayeeInMonth(String payee, String month);

  /// Same, for an earlier month; month may carry the year.
  ///
  /// In en, this message translates to:
  /// **'From {payee} in {month}'**
  String txnPayerInMonth(String payee, String month);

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

  /// Insights section title on the Overview tab, over spent and received.
  ///
  /// In en, this message translates to:
  /// **'Month overview'**
  String get insightsMonthOverviewTitle;

  /// Insights section title on the Received tab.
  ///
  /// In en, this message translates to:
  /// **'Money received'**
  String get insightsReceivedTitle;

  /// Title of the empty category chart card on Insights.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet'**
  String get insightsCategoriesTitle;

  /// Message of the empty category chart card on Insights.
  ///
  /// In en, this message translates to:
  /// **'Where your money went shows here once this month has spending.'**
  String get insightsCategoriesMessage;

  /// Empty Received chart on Insights.
  ///
  /// In en, this message translates to:
  /// **'Where your money came from shows here once this month has money received.'**
  String get insightsCategoriesReceivedMessage;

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
  /// **'No budgets yet'**
  String get budgetsEmptyTitle;

  /// Message of the Budgets empty state.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly limit and see what is left as you spend.'**
  String get budgetsEmptyMessage;

  /// Title of the Splits empty state.
  ///
  /// In en, this message translates to:
  /// **'No open splits'**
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
  /// **'Your spending adds itself up.'**
  String get welcomeTitle;

  /// Body of the first onboarding screen.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads your bank messages on this phone. It asks only when unsure, and splits bills with friends. Your messages never leave the phone.'**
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

  /// Fifth point of the SMS disclosure: the background read for payment alerts.
  ///
  /// In en, this message translates to:
  /// **'While payment alerts are on, Fincy reads new bank SMS in the background to notify you, and the messages never leave your phone.'**
  String get disclosureAlerts;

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

  /// Title of the import screen while the inbox is read again after a parser update.
  ///
  /// In en, this message translates to:
  /// **'Reading your past SMS again'**
  String get importRescanTitle;

  /// Explains why the inbox is being read again.
  ///
  /// In en, this message translates to:
  /// **'Fincy learned new bank formats.'**
  String get importRescanBody;

  /// Title of the import screen when it is done.
  ///
  /// In en, this message translates to:
  /// **'Reading finished'**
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
  /// **'Reading stopped'**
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

  /// Button of the Budgets empty state.
  ///
  /// In en, this message translates to:
  /// **'Set a budget'**
  String get budgetsEmptyAction;

  /// Tooltip of the add button on the Budgets tab.
  ///
  /// In en, this message translates to:
  /// **'Add a budget'**
  String get budgetsAdd;

  /// Loading message of the Budgets tab.
  ///
  /// In en, this message translates to:
  /// **'Reading your budgets'**
  String get budgetsLoading;

  /// Title of the Budgets error state.
  ///
  /// In en, this message translates to:
  /// **'Budgets did not load'**
  String get budgetsErrorTitle;

  /// Message of the Budgets error state.
  ///
  /// In en, this message translates to:
  /// **'Your limits are safe.'**
  String get budgetsErrorMessage;

  /// Retry button of the Budgets error state.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get budgetsErrorRetry;

  /// Title of the overall budget gauge.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get budgetsOverallTitle;

  /// Section title above the category budgets.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get budgetsCategoriesTitle;

  /// Spent of the monthly limit, e.g. ₹400 of ₹1,000.
  ///
  /// In en, this message translates to:
  /// **'{spent} of {limit}'**
  String budgetsOfLimit(String spent, String limit);

  /// What remains of a budget.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String budgetsLeft(String amount);

  /// How far a budget is exceeded.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String budgetsOver(String amount);

  /// Caption under the Budgets title: the month and how far through it we are, e.g. December · 26 of 31 days.
  ///
  /// In en, this message translates to:
  /// **'{month} · {day} of {days} days'**
  String budgetsMonthProgress(String month, int day, int days);

  /// Under the big amount in the gauge: what is left of the monthly limit.
  ///
  /// In en, this message translates to:
  /// **'left of {limit}'**
  String budgetsLeftOf(String limit);

  /// Under the big amount in the gauge when the monthly limit is exceeded.
  ///
  /// In en, this message translates to:
  /// **'over your {limit} limit'**
  String budgetsOverLimit(String limit);

  /// Pill under the gauge: how much can be spent each remaining day.
  ///
  /// In en, this message translates to:
  /// **'About {amount} a day for {days, plural, =1{1 day} other{{days} days}}'**
  String budgetsPerDay(String amount, int days);

  /// Pill under the gauge when the monthly limit is exceeded.
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get budgetsOverPill;

  /// Locked card title on the Budgets tab for the free plan.
  ///
  /// In en, this message translates to:
  /// **'Category budgets are on Premium'**
  String get budgetsLockedTitle;

  /// Locked card benefit on the Budgets tab.
  ///
  /// In en, this message translates to:
  /// **'Set a limit for food, travel and more, and watch each one fill up.'**
  String get budgetsLockedBenefit;

  /// Helper line under the category choices on the new-budget screen.
  ///
  /// In en, this message translates to:
  /// **'Overall is free. Pick a category with Premium.'**
  String get budgetNewCategoryHint;

  /// Title of the new-budget screen.
  ///
  /// In en, this message translates to:
  /// **'New budget'**
  String get budgetNewTitle;

  /// Title of the budget form when the chosen category already has a budget.
  ///
  /// In en, this message translates to:
  /// **'Edit budget'**
  String get budgetEditTitle;

  /// Label of the budget amount field.
  ///
  /// In en, this message translates to:
  /// **'Monthly limit in rupees'**
  String get budgetNewAmountLabel;

  /// Error under the budget amount field.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount above zero, up to 1,00,00,000 rupees.'**
  String get budgetNewAmountInvalid;

  /// Heading above the budget category choices.
  ///
  /// In en, this message translates to:
  /// **'Applies to'**
  String get budgetNewCategoryTitle;

  /// Category choice: all spending.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get budgetNewOverall;

  /// Semantic hint on a category choice that needs Premium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get budgetNewLockedHint;

  /// Save button of the new-budget screen.
  ///
  /// In en, this message translates to:
  /// **'Save budget'**
  String get budgetNewSave;

  /// New budget screen: tooltip of the icon that removes the picked choice's budget.
  ///
  /// In en, this message translates to:
  /// **'Remove budget'**
  String get budgetRemove;

  /// Confirm dialog title. name is Overall or a category name.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} budget?'**
  String budgetRemoveTitle(String name);

  /// Confirm dialog body for removing a budget.
  ///
  /// In en, this message translates to:
  /// **'Your payments stay. Only the limit goes.'**
  String get budgetRemoveMessage;

  /// Confirm dialog button that removes the budget.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get budgetRemoveConfirm;

  /// Snack after a budget was removed.
  ///
  /// In en, this message translates to:
  /// **'Budget removed'**
  String get budgetRemoved;

  /// Snack when removing a budget failed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the budget. Try again.'**
  String get budgetRemoveFailed;

  /// Error when saving a budget failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the budget. Try again.'**
  String get budgetNewFailed;

  /// Back button of the new-budget screen.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get budgetNewBack;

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

  /// Name of the health spending category.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get categoryHealth;

  /// Name of the investments category.
  ///
  /// In en, this message translates to:
  /// **'Investments'**
  String get categoryInvestments;

  /// Name of the mobile & internet spending category.
  ///
  /// In en, this message translates to:
  /// **'Mobile & internet'**
  String get categoryPhoneInternet;

  /// Name of the education spending category.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get categoryEducation;

  /// Name of the personal care spending category.
  ///
  /// In en, this message translates to:
  /// **'Personal care'**
  String get categoryPersonalCare;

  /// Name of the fitness & sports spending category.
  ///
  /// In en, this message translates to:
  /// **'Fitness & sports'**
  String get categoryFitness;

  /// Name of the home & repairs spending category.
  ///
  /// In en, this message translates to:
  /// **'Home & repairs'**
  String get categoryHomeCare;

  /// Name of the home help & laundry spending category.
  ///
  /// In en, this message translates to:
  /// **'Home help & laundry'**
  String get categoryHouseholdHelp;

  /// Name of the vehicle care spending category.
  ///
  /// In en, this message translates to:
  /// **'Vehicle care'**
  String get categoryVehicle;

  /// Name of the kids spending category.
  ///
  /// In en, this message translates to:
  /// **'Kids'**
  String get categoryKids;

  /// Name of the pets spending category.
  ///
  /// In en, this message translates to:
  /// **'Pets'**
  String get categoryPets;

  /// Name of the gifts spending category.
  ///
  /// In en, this message translates to:
  /// **'Gifts'**
  String get categoryGifts;

  /// Name of the donations spending category.
  ///
  /// In en, this message translates to:
  /// **'Donations'**
  String get categoryDonations;

  /// Name of the insurance spending category.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get categoryInsurance;

  /// Name of the loan & emi spending category.
  ///
  /// In en, this message translates to:
  /// **'Loan & EMI'**
  String get categoryLoanEmi;

  /// Name of the taxes & fees spending category.
  ///
  /// In en, this message translates to:
  /// **'Taxes & fees'**
  String get categoryTaxesFees;

  /// Name of the cash withdrawal spending category.
  ///
  /// In en, this message translates to:
  /// **'Cash withdrawal'**
  String get categoryCash;

  /// Name of the other spending category.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// Name of the salary income category.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get categorySalary;

  /// Name of the refund income category.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get categoryRefund;

  /// Name of the interest income category.
  ///
  /// In en, this message translates to:
  /// **'Interest'**
  String get categoryInterest;

  /// Name of the cashback income category.
  ///
  /// In en, this message translates to:
  /// **'Cashback'**
  String get categoryCashback;

  /// Name of the investment returns income category.
  ///
  /// In en, this message translates to:
  /// **'Investment returns'**
  String get categoryInvestmentReturns;

  /// Name of the income category for money from people.
  ///
  /// In en, this message translates to:
  /// **'From friends & family'**
  String get categoryFromPeople;

  /// Name of the other income category.
  ///
  /// In en, this message translates to:
  /// **'Other income'**
  String get categoryOtherIncome;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your profile'**
  String get profileLoading;

  /// No description provided for @profileLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load'**
  String get profileLoadErrorTitle;

  /// No description provided for @profileLoadErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get profileLoadErrorMessage;

  /// No description provided for @profileRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get profileRetry;

  /// No description provided for @profileActionFailed.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Try again.'**
  String get profileActionFailed;

  /// No description provided for @profileReauthPhone.
  ///
  /// In en, this message translates to:
  /// **'Confirm your phone number to delete the account.'**
  String get profileReauthPhone;

  /// No description provided for @profileEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditAction;

  /// No description provided for @profileOrbLabel.
  ///
  /// In en, this message translates to:
  /// **'Your orb'**
  String get profileOrbLabel;

  /// No description provided for @profilePersonalityStarting.
  ///
  /// In en, this message translates to:
  /// **'Getting started'**
  String get profilePersonalityStarting;

  /// No description provided for @profilePersonalitySaver.
  ///
  /// In en, this message translates to:
  /// **'Steady saver'**
  String get profilePersonalitySaver;

  /// No description provided for @profilePersonalityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get profilePersonalityBalanced;

  /// No description provided for @profilePersonalityTight.
  ///
  /// In en, this message translates to:
  /// **'Tight month'**
  String get profilePersonalityTight;

  /// No description provided for @profilePersonalityOver.
  ///
  /// In en, this message translates to:
  /// **'Overspending'**
  String get profilePersonalityOver;

  /// No description provided for @planPremium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get planPremium;

  /// No description provided for @planFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get planFree;

  /// No description provided for @profileStatSavings.
  ///
  /// In en, this message translates to:
  /// **'Savings rate, last month'**
  String get profileStatSavings;

  /// No description provided for @profileStatPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments tracked'**
  String get profileStatPayments;

  /// No description provided for @profileStatMonths.
  ///
  /// In en, this message translates to:
  /// **'Months tracked'**
  String get profileStatMonths;

  /// No description provided for @profileGroupYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get profileGroupYou;

  /// No description provided for @profileGroupMoney.
  ///
  /// In en, this message translates to:
  /// **'Your money'**
  String get profileGroupMoney;

  /// No description provided for @profileGroupApp.
  ///
  /// In en, this message translates to:
  /// **'The app'**
  String get profileGroupApp;

  /// No description provided for @yearTitle.
  ///
  /// In en, this message translates to:
  /// **'Your year'**
  String get yearTitle;

  /// No description provided for @milestonesTitle.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get milestonesTitle;

  /// No description provided for @inviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get inviteTitle;

  /// No description provided for @banksTitle.
  ///
  /// In en, this message translates to:
  /// **'Bank accounts'**
  String get banksTitle;

  /// No description provided for @upiTitle.
  ///
  /// In en, this message translates to:
  /// **'My UPI IDs'**
  String get upiTitle;

  /// No description provided for @profileRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments'**
  String get profileRecurring;

  /// No description provided for @rulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories and rules'**
  String get rulesTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help and what is new'**
  String get helpTitle;

  /// No description provided for @editProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileTitle;

  /// No description provided for @editProfileOrbColour.
  ///
  /// In en, this message translates to:
  /// **'Orb colour'**
  String get editProfileOrbColour;

  /// No description provided for @editProfileName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get editProfileName;

  /// No description provided for @editProfileNameError.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get editProfileNameError;

  /// No description provided for @editProfileEmail.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get editProfileEmail;

  /// No description provided for @editProfileEmailError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get editProfileEmailError;

  /// No description provided for @editProfileSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editProfileSave;

  /// No description provided for @editProfileSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get editProfileSaving;

  /// No description provided for @profileRingOf.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String profileRingOf(int total);

  /// Caption under the rule count on the rules page.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{rule} other{rules}}'**
  String profileRulesRing(int count);

  /// No description provided for @banksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No accounts yet'**
  String get banksEmptyTitle;

  /// No description provided for @banksEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Accounts show up here as Fincy reads your bank messages.'**
  String get banksEmptyMessage;

  /// No description provided for @upiEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No UPI IDs yet'**
  String get upiEmptyTitle;

  /// No description provided for @upiEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Fincy cannot tell your own UPI IDs from payees yet, so none are listed.'**
  String get upiEmptyMessage;

  /// No description provided for @languageNote.
  ///
  /// In en, this message translates to:
  /// **'The app is in English for now. More Indian languages are coming.'**
  String get languageNote;

  /// No description provided for @inviteBody.
  ///
  /// In en, this message translates to:
  /// **'Friends who join with your code get 30 days of Premium, and so do you.'**
  String get inviteBody;

  /// No description provided for @inviteYourCode.
  ///
  /// In en, this message translates to:
  /// **'Your code'**
  String get inviteYourCode;

  /// No description provided for @inviteCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get inviteCopy;

  /// No description provided for @inviteCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get inviteCopied;

  /// No description provided for @helpWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What is new'**
  String get helpWhatsNew;

  /// No description provided for @helpQuestions.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get helpQuestions;

  /// No description provided for @helpNew1Title.
  ///
  /// In en, this message translates to:
  /// **'New look'**
  String get helpNew1Title;

  /// No description provided for @helpNew1Body.
  ///
  /// In en, this message translates to:
  /// **'Big type and silk colour cards, in Paper and Ink.'**
  String get helpNew1Body;

  /// No description provided for @helpNew2Title.
  ///
  /// In en, this message translates to:
  /// **'Split limit'**
  String get helpNew2Title;

  /// No description provided for @helpNew2Body.
  ///
  /// In en, this message translates to:
  /// **'3 free splits a day, then a short wait.'**
  String get helpNew2Body;

  /// No description provided for @helpNew3Title.
  ///
  /// In en, this message translates to:
  /// **'Trends'**
  String get helpNew3Title;

  /// No description provided for @helpNew3Body.
  ///
  /// In en, this message translates to:
  /// **'A year of spending, month by month.'**
  String get helpNew3Body;

  /// No description provided for @helpFaq1Q.
  ///
  /// In en, this message translates to:
  /// **'Why does Fincy need SMS access?'**
  String get helpFaq1Q;

  /// No description provided for @helpFaq1A.
  ///
  /// In en, this message translates to:
  /// **'Bank alerts are where most payments are written down. Fincy reads transaction messages on your phone and ignores everything else.'**
  String get helpFaq1A;

  /// Help question 1 on iPhone.
  ///
  /// In en, this message translates to:
  /// **'How does Fincy see my payments?'**
  String get helpFaq1QIos;

  /// Help answer 1 on iPhone: only the sources that work there today.
  ///
  /// In en, this message translates to:
  /// **'From bank emails if you link Gmail, bank statements you import and payments you add by hand.'**
  String get helpFaq1AIos;

  /// No description provided for @helpFaq2Q.
  ///
  /// In en, this message translates to:
  /// **'Is my data uploaded?'**
  String get helpFaq2Q;

  /// No description provided for @helpFaq2A.
  ///
  /// In en, this message translates to:
  /// **'Your payments and categories stay on this phone. Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.'**
  String get helpFaq2A;

  /// No description provided for @helpFaq3Q.
  ///
  /// In en, this message translates to:
  /// **'How are splits counted?'**
  String get helpFaq3Q;

  /// No description provided for @helpFaq3A.
  ///
  /// In en, this message translates to:
  /// **'Each expense you split counts once, however many people share it. Free includes 3 a day, and 2 more after a short wait; Premium has no limit.'**
  String get helpFaq3A;

  /// No description provided for @helpFaq4Q.
  ///
  /// In en, this message translates to:
  /// **'How do I cancel Premium?'**
  String get helpFaq4Q;

  /// No description provided for @helpFaq4A.
  ///
  /// In en, this message translates to:
  /// **'Open Settings, then Plan, and choose Manage. You keep Premium until the end of the period you paid for.'**
  String get helpFaq4A;

  /// No description provided for @rulesIntro.
  ///
  /// In en, this message translates to:
  /// **'What Fincy learned from your corrections. Remove a rule and Fincy asks about it again.'**
  String get rulesIntro;

  /// No description provided for @rulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No rules yet. Fincy learns one each time you correct a category.'**
  String get rulesEmpty;

  /// No description provided for @rulesAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a rule'**
  String get rulesAddTitle;

  /// No description provided for @rulesPatternLabel.
  ///
  /// In en, this message translates to:
  /// **'Payee name or UPI ID'**
  String get rulesPatternLabel;

  /// No description provided for @rulesAdd.
  ///
  /// In en, this message translates to:
  /// **'Save rule'**
  String get rulesAdd;

  /// No description provided for @yearEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a budget first'**
  String get yearEmptyTitle;

  /// No description provided for @yearEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Your year shows the days you stayed under your overall monthly budget.'**
  String get yearEmptyMessage;

  /// No description provided for @yearEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Open Budgets'**
  String get yearEmptyAction;

  /// No description provided for @yearLegend.
  ///
  /// In en, this message translates to:
  /// **'Teal dots are days under budget.'**
  String get yearLegend;

  /// No description provided for @milestoneTracked30.
  ///
  /// In en, this message translates to:
  /// **'30 days tracked'**
  String get milestoneTracked30;

  /// No description provided for @milestoneTracked90.
  ///
  /// In en, this message translates to:
  /// **'90 days tracked'**
  String get milestoneTracked90;

  /// No description provided for @milestonePayments100.
  ///
  /// In en, this message translates to:
  /// **'100 payments tracked'**
  String get milestonePayments100;

  /// No description provided for @milestonePayments500.
  ///
  /// In en, this message translates to:
  /// **'500 payments tracked'**
  String get milestonePayments500;

  /// No description provided for @milestoneFirstRule.
  ///
  /// In en, this message translates to:
  /// **'Teach Fincy a rule'**
  String get milestoneFirstRule;

  /// No description provided for @milestoneInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend'**
  String get milestoneInvite;

  /// No description provided for @milestonesGroupDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get milestonesGroupDone;

  /// No description provided for @milestonesGroupProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get milestonesGroupProgress;

  /// No description provided for @milestonesGroupTodo.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get milestonesGroupTodo;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// Settings row and page title: choose the order of the bottom tabs.
  ///
  /// In en, this message translates to:
  /// **'Tab order'**
  String get settingsTabOrder;

  /// Tab order page: how to reorder.
  ///
  /// In en, this message translates to:
  /// **'Move a tab with the arrows. The first tab is where the app opens.'**
  String get tabOrderHint;

  /// Tab order page: button that puts the tabs back in the original order.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get tabOrderReset;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsAppLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get settingsAppLock;

  /// No description provided for @settingsYourData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get settingsYourData;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Data and privacy'**
  String get settingsPrivacy;

  /// No description provided for @settingsCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get settingsCategories;

  /// No description provided for @settingsImport.
  ///
  /// In en, this message translates to:
  /// **'Re-read messages'**
  String get settingsImport;

  /// No description provided for @settingsExport.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get settingsExport;

  /// No description provided for @settingsPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get settingsPlan;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// No description provided for @settingsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDelete;

  /// No description provided for @amountHiddenLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount hidden'**
  String get amountHiddenLabel;

  /// No description provided for @settingsHideAmounts.
  ///
  /// In en, this message translates to:
  /// **'Hide amounts on Home'**
  String get settingsHideAmounts;

  /// No description provided for @settingsHideAmountsSub.
  ///
  /// In en, this message translates to:
  /// **'Shows ₹ •••• until you tap the total'**
  String get settingsHideAmountsSub;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutVersion;

  /// No description provided for @aboutLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get aboutLicences;

  /// No description provided for @aboutPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get aboutPrivacyPolicy;

  /// No description provided for @aboutTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get aboutTerms;

  /// No description provided for @aboutLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link.'**
  String get aboutLinkFailed;

  /// No description provided for @planManage.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get planManage;

  /// No description provided for @planManageFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the store page.'**
  String get planManageFailed;

  /// No description provided for @planRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get planRestore;

  /// No description provided for @planRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get planRestoring;

  /// No description provided for @planRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Premium restored.'**
  String get planRestoreSuccess;

  /// No description provided for @planRestoreNone.
  ///
  /// In en, this message translates to:
  /// **'No purchases found for this store account.'**
  String get planRestoreNone;

  /// No description provided for @planRestoreError.
  ///
  /// In en, this message translates to:
  /// **'Could not restore. Try again.'**
  String get planRestoreError;

  /// No description provided for @planRestoreOwned.
  ///
  /// In en, this message translates to:
  /// **'That purchase belongs to another Fincy account.'**
  String get planRestoreOwned;

  /// No description provided for @notifyIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose what Fincy puts in your inbox and whether it sends split updates. Alerts on your lock screen follow your phone settings.'**
  String get notifyIntro;

  /// No description provided for @notifyPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get notifyPayments;

  /// No description provided for @notifyPaymentsSub.
  ///
  /// In en, this message translates to:
  /// **'Money in and out, as Fincy reads it'**
  String get notifyPaymentsSub;

  /// No description provided for @importSectionIntro.
  ///
  /// In en, this message translates to:
  /// **'Fincy re-reads all your messages: SMS on this phone, your linked email and payment notifications. It adds the payments it finds.'**
  String get importSectionIntro;

  /// Pill text while a full re-read of every message source runs.
  ///
  /// In en, this message translates to:
  /// **'Re-reading all messages'**
  String get refreshHardStarted;

  /// Pill text when a full re-read was asked for again too soon, so only new messages were checked.
  ///
  /// In en, this message translates to:
  /// **'Up to date · checked for new messages'**
  String get refreshHardTooSoon;

  /// No description provided for @importSectionIos.
  ///
  /// In en, this message translates to:
  /// **'An iPhone has no SMS inbox to read. Add payments by hand, link Gmail or import a bank statement.'**
  String get importSectionIos;

  /// No description provided for @importSectionIdle.
  ///
  /// In en, this message translates to:
  /// **'Tap Read again to check all your messages.'**
  String get importSectionIdle;

  /// No description provided for @importSectionRunning.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importSectionRunning;

  /// No description provided for @importAgain.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get importAgain;

  /// No description provided for @exportIntro.
  ///
  /// In en, this message translates to:
  /// **'Save your ledger as a CSV file for a spreadsheet. Amounts are in rupees and dates are in IST.'**
  String get exportIntro;

  /// No description provided for @exportAction.
  ///
  /// In en, this message translates to:
  /// **'Export as CSV'**
  String get exportAction;

  /// No description provided for @exportBusy.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get exportBusy;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export. Try again.'**
  String get exportFailed;

  /// How many transactions the CSV export holds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No transactions to export} =1{1 transaction} other{{count} transactions}}'**
  String exportCount(int count);

  /// No description provided for @privacyBody.
  ///
  /// In en, this message translates to:
  /// **'Your payments and categories stay on this phone. Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.'**
  String get privacyBody;

  /// No description provided for @planPremiumBody.
  ///
  /// In en, this message translates to:
  /// **'You have Premium.'**
  String get planPremiumBody;

  /// No description provided for @planFreeBody.
  ///
  /// In en, this message translates to:
  /// **'You are on the Free plan.'**
  String get planFreeBody;

  /// No description provided for @planUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Premium'**
  String get planUpgrade;

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutTitle;

  /// No description provided for @signOutMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes your Fincy data from this phone: your payments, budgets, rules and settings. Your account and your splits stay on our servers. Signing in again and letting Fincy read your messages brings back only the payments Fincy finds in your messages. Payments you added by hand or imported from a bank statement do not come back.'**
  String get signOutMessage;

  /// Sign-out warning on iPhone, which cannot read past messages.
  ///
  /// In en, this message translates to:
  /// **'This removes your Fincy data from this phone: your payments, budgets, rules and settings. Your account and your splits stay on our servers. Signing in again does not bring back your payments, including ones you added by hand or imported from a bank statement.'**
  String get signOutMessageIos;

  /// No description provided for @signOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutConfirm;

  /// No description provided for @signOutAll.
  ///
  /// In en, this message translates to:
  /// **'Sign out of all devices'**
  String get signOutAll;

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteTitle;

  /// No description provided for @deleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This deletes your account and everything stored on our servers, then clears the payments on this phone. It cannot be undone. You will be asked to sign in again to confirm.'**
  String get deleteMessage;

  /// No description provided for @deleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Verify and delete'**
  String get deleteConfirm;

  /// No description provided for @banksPayments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} payment} other{{count} payments}}'**
  String banksPayments(int count);

  /// No description provided for @languageSelected.
  ///
  /// In en, this message translates to:
  /// **'{language}, selected'**
  String languageSelected(String language);

  /// No description provided for @inviteCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Your code, {code}'**
  String inviteCodeLabel(String code);

  /// No description provided for @inviteJoined.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No one has joined yet} one{{count} friend joined} other{{count} friends joined}}'**
  String inviteJoined(int count);

  /// No description provided for @inviteMonthsEarned.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} free month earned} other{{count} free months earned}}'**
  String inviteMonthsEarned(int count);

  /// No description provided for @rulesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} rule} other{{count} rules}}'**
  String rulesCount(int count);

  /// No description provided for @rulesRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove rule for {pattern}'**
  String rulesRemove(String pattern);

  /// No description provided for @yearUnder.
  ///
  /// In en, this message translates to:
  /// **'{under} of {tracked} days under budget'**
  String yearUnder(int under, int tracked);

  /// No description provided for @yearBestMonthLabel.
  ///
  /// In en, this message translates to:
  /// **'Best month'**
  String get yearBestMonthLabel;

  /// No description provided for @yearBestMonthValue.
  ///
  /// In en, this message translates to:
  /// **'{month} · {days, plural, =1{1 day} other{{days} days}}'**
  String yearBestMonthValue(String month, int days);

  /// No description provided for @yearLongestStreakLabel.
  ///
  /// In en, this message translates to:
  /// **'Longest streak'**
  String get yearLongestStreakLabel;

  /// No description provided for @yearStreakValue.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}}'**
  String yearStreakValue(int days);

  /// No description provided for @milestoneProgress.
  ///
  /// In en, this message translates to:
  /// **'{value} of {target}'**
  String milestoneProgress(int value, int target);

  /// No description provided for @milestonesDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String milestonesDone(int done, int total);

  /// No description provided for @milestonesLeft.
  ///
  /// In en, this message translates to:
  /// **'{progress} in progress, {todo} to go'**
  String milestonesLeft(int progress, int todo);

  /// No description provided for @deleteDataRemainsTitle.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get deleteDataRemainsTitle;

  /// No description provided for @deleteDataRemainsMessage.
  ///
  /// In en, this message translates to:
  /// **'Your account is deleted. We couldn\'t clear this phone\'s data. Open Settings, then Apps, then Fincy, then Clear storage, or reinstall the app.'**
  String get deleteDataRemainsMessage;

  /// iPhone: the account was deleted but the local wipe failed.
  ///
  /// In en, this message translates to:
  /// **'Your account is deleted. We couldn\'t clear this phone\'s data. Delete Fincy from your iPhone and install it again.'**
  String get deleteDataRemainsMessageIos;

  /// No description provided for @deleteDataRemainsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get deleteDataRemainsContinue;

  /// Action on the Recent header of Home: opens all transactions.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get homeSeeAll;

  /// Spoken label of the search button on Home.
  ///
  /// In en, this message translates to:
  /// **'Search transactions'**
  String get homeSearchLabel;

  /// Spoken label of the bell on Home.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get homeBellLabel;

  /// Spoken label of the bell on Home when notifications are unread.
  ///
  /// In en, this message translates to:
  /// **'Inbox, {count} unread'**
  String homeBellUnread(int count);

  /// Spoken label of the profile orb on Home.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get homeAvatarLabel;

  /// Title of the all-transactions screen.
  ///
  /// In en, this message translates to:
  /// **'All transactions'**
  String get transactionsTitle;

  /// Hint of the search box on the all-transactions screen.
  ///
  /// In en, this message translates to:
  /// **'Payee, category or amount'**
  String get transactionsSearchHint;

  /// Spoken label of the search box.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get transactionsSearchLabel;

  /// Filter chip: debits and credits.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get transactionsDirectionAll;

  /// Filter chip: debits only.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get transactionsDirectionSpent;

  /// Filter chip: credits only.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get transactionsDirectionReceived;

  /// Filter chip: no date limit.
  ///
  /// In en, this message translates to:
  /// **'Any date'**
  String get transactionsDateAny;

  /// Filter chip: the last seven days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get transactionsDateWeek;

  /// Filter chip: the current month.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get transactionsDateThisMonth;

  /// Filter chip: the month before.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get transactionsDateLastMonth;

  /// Filter chip: every category.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get transactionsCategoryAll;

  /// Filter chip: every subcategory of the chosen category.
  ///
  /// In en, this message translates to:
  /// **'All {category}'**
  String transactionsSubcategoryAll(String category);

  /// Title when the ledger is empty.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get transactionsEmptyTitle;

  /// Message when the ledger is empty.
  ///
  /// In en, this message translates to:
  /// **'Payments Fincy finds will be listed here.'**
  String get transactionsEmptyMessage;

  /// Title when the search and filters match nothing.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get transactionsNoMatchTitle;

  /// Message when nothing matches.
  ///
  /// In en, this message translates to:
  /// **'Try another search or clear the filters.'**
  String get transactionsNoMatchMessage;

  /// Button that resets the search and filters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get transactionsClearFilters;

  /// A date range on the filter chip of a chart's slice, e.g. 1 Oct to 9 Dec.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String transactionsRangeChip(String from, String to);

  /// Screen reader label of the chart-slice chip, which clears it.
  ///
  /// In en, this message translates to:
  /// **'Clear filter {filter}'**
  String transactionsClearChip(String filter);

  /// Screen reader label of a habit or pattern card that opens the payments behind it.
  ///
  /// In en, this message translates to:
  /// **'Show payments for {name}'**
  String habitShowPayments(String name);

  /// Screen reader hint of a chart that opens the matching transactions.
  ///
  /// In en, this message translates to:
  /// **'Opens these payments'**
  String get chartOpensPayments;

  /// Screen reader hint of a chart that opens the month calendar.
  ///
  /// In en, this message translates to:
  /// **'Opens the calendar'**
  String get chartOpensCalendar;

  /// Title of the locked card under the last three months for Free users.
  ///
  /// In en, this message translates to:
  /// **'Older transactions'**
  String get transactionsLockedTitle;

  /// Text of the locked card for older transactions.
  ///
  /// In en, this message translates to:
  /// **'Free shows the last 3 months. Premium keeps your full history.'**
  String get transactionsLockedBenefit;

  /// Satellite chip on the inbox rings: how many notifications are unread.
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String inboxNewCount(int count);

  /// Satellite chip on the inbox rings: how many notifications there are.
  ///
  /// In en, this message translates to:
  /// **'{count} total'**
  String inboxTotalCount(int count);

  /// Label above the month's spent total on the All transactions summary card.
  ///
  /// In en, this message translates to:
  /// **'Spent this month'**
  String get transactionsMonthSpent;

  /// Label above the month's received total on the same card.
  ///
  /// In en, this message translates to:
  /// **'Received this month'**
  String get transactionsMonthReceived;

  /// Days a filtered summary covers, e.g. 1-7 Dec or 28 Nov-4 Dec.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to}'**
  String transactionsSummaryRange(String from, String to);

  /// Label of the summary card on the list opened from the Home to-review pill; the card counts the rows and shows no amount.
  ///
  /// In en, this message translates to:
  /// **'Payments to review'**
  String get transactionsSummaryReview;

  /// Label of the summary card on the list opened from the Home unsure pill; the card counts the rows and shows no amount.
  ///
  /// In en, this message translates to:
  /// **'Unsure payments'**
  String get transactionsSummaryUnsure;

  /// Label above the total on the All transactions summary while a filter narrows the list, e.g. Spent 1-7 Dec.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, received{Received {range}} other{Spent {range}}}'**
  String transactionsSummarySlice(String kind, String range);

  /// Period in a filtered summary label, after "Spent" or "Received".
  ///
  /// In en, this message translates to:
  /// **'this month'**
  String get transactionsPeriodThisMonth;

  /// Same, for last month.
  ///
  /// In en, this message translates to:
  /// **'last month'**
  String get transactionsPeriodLastMonth;

  /// Same, for the last 7 days.
  ///
  /// In en, this message translates to:
  /// **'in the last 7 days'**
  String get transactionsPeriodWeek;

  /// Same, when no date filter is on.
  ///
  /// In en, this message translates to:
  /// **'· all time'**
  String get transactionsPeriodAll;

  /// Same, on Free, which shows only the last 3 months.
  ///
  /// In en, this message translates to:
  /// **'· last 3 months'**
  String get transactionsPeriodFree;

  /// Label above the total on the All transactions summary when the list is one merchant's or payee's payments, e.g. Spent at Blinkit 1-9 Dec.
  ///
  /// In en, this message translates to:
  /// **'Spent at {name} {range}'**
  String transactionsSummaryAt(String name, String range);

  /// Pill on the summary card: money received this month, amount with a plus sign.
  ///
  /// In en, this message translates to:
  /// **'{amount} in'**
  String transactionsMonthIn(String amount);

  /// Pill on the summary card: how many payments this month.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}}'**
  String transactionsMonthPayments(int count);

  /// Day header over today's transactions.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get transactionsToday;

  /// Spoken label of the month ring on the summary card.
  ///
  /// In en, this message translates to:
  /// **'{month}, day {day} of {days}'**
  String transactionsMonthLabel(String month, int day, int days);

  /// Title of the notifications screen.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inboxTitle;

  /// Title when there are no notifications.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get inboxEmptyTitle;

  /// Message when there are no notifications.
  ///
  /// In en, this message translates to:
  /// **'Payments and new patterns show up here.'**
  String get inboxEmptyMessage;

  /// Action that marks every notification read.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get inboxMarkAllRead;

  /// Action that removes every notification.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get inboxClear;

  /// Spoken at the start of an unread notification.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get inboxUnread;

  /// A payment notification for money going out.
  ///
  /// In en, this message translates to:
  /// **'Spent {amount} at {payee}'**
  String inboxPaymentSpent(String amount, String payee);

  /// A payment notification for money coming in.
  ///
  /// In en, this message translates to:
  /// **'Received {amount} from {payee}'**
  String inboxPaymentReceived(String amount, String payee);

  /// A payment notification for money moved between the user's own accounts.
  ///
  /// In en, this message translates to:
  /// **'Moved {amount} · {payee}'**
  String inboxPaymentMoved(String amount, String payee);

  /// A payment notification for a credit card bill; payee usually names the card bill.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} · {payee}'**
  String inboxPaymentCardBill(String amount, String payee);

  /// A payment notification for a payment that is now linked with others.
  ///
  /// In en, this message translates to:
  /// **'Linked · {amount} · {payee}'**
  String inboxPaymentLinked(String amount, String payee);

  /// Inbox row of a message the user marked as not a payment.
  ///
  /// In en, this message translates to:
  /// **'Not a payment: {amount} · {payee}'**
  String inboxPaymentNot(String amount, String payee);

  /// A payment notification for a payment Fincy could not place.
  ///
  /// In en, this message translates to:
  /// **'Check this: {amount} · {payee}'**
  String inboxPaymentCheck(String amount, String payee);

  /// Sign-in tagline, second line.
  ///
  /// In en, this message translates to:
  /// **'Split it without the maths.'**
  String get signInTagline2;

  /// Truecaller one-tap sign-in button.
  ///
  /// In en, this message translates to:
  /// **'One-tap login'**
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

  /// Sign-in: the line under the buttons; {terms} and {privacy} are links.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to the {terms} and {privacy}.'**
  String signInTerms(String terms, String privacy);

  /// Sign-in: the Terms link inside signInTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get signInTermsLink;

  /// Sign-in: the Privacy Policy link inside signInTerms.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get signInPrivacyLink;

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
  /// **'This sign-in method is not available on this phone. Use another one.'**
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
  /// **'Fincy is reading the code from your SMS. You can also type it.'**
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
  /// **'Split updates'**
  String get notifSplit;

  /// First run, notifications step: the payment alerts row and chip.
  ///
  /// In en, this message translates to:
  /// **'Payment alerts'**
  String get notifPayments;

  /// First run, notifications step: what payment alerts do.
  ///
  /// In en, this message translates to:
  /// **'Hear about new payments, with Split and Change category.'**
  String get notifPaymentsBody;

  /// Notifications point 1 body.
  ///
  /// In en, this message translates to:
  /// **'Invites, new splits and settlements from your people.'**
  String get notifSplitBody;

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

  /// Lock screen body.
  ///
  /// In en, this message translates to:
  /// **'Use your phone\'s screen lock to continue.'**
  String get lockBody;

  /// Lock screen line under the title.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get lockWelcome;

  /// Lock screen unlock button.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get lockButton;

  /// Lock screen: authentication failed.
  ///
  /// In en, this message translates to:
  /// **'Could not unlock. Try again.'**
  String get lockFailed;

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
  /// **'Per-category budgets'**
  String get paywallFeatureBudgets;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Recurring and subscription detection'**
  String get paywallFeatureRecurring;

  /// Premium benefit.
  ///
  /// In en, this message translates to:
  /// **'Unlimited splits'**
  String get paywallFeatureSplits;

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

  /// Text link under the plans that opens the terms page.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get paywallTerms;

  /// Title of the terms page.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get termsTitle;

  /// Banner on the terms page while the legal text is not final.
  ///
  /// In en, this message translates to:
  /// **'Placeholder text. The final terms replace this page before release.'**
  String get termsPlaceholder;

  /// Placeholder body of the terms page.
  ///
  /// In en, this message translates to:
  /// **'Fincy keeps your payments and categories on this phone. Splits with people on Fincy are kept on our server. Premium is billed by your store account and renews until you cancel it there. You can restore a purchase on any phone signed in to the same store account.'**
  String get termsBody;

  /// Shown when the store is unavailable.
  ///
  /// In en, this message translates to:
  /// **'Standard prices. Your store shows the final price before you pay. Cancel anytime in your store account.'**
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

  /// Title shown instead of a total while Fincy is still reading the user's messages.
  ///
  /// In en, this message translates to:
  /// **'Reading your messages'**
  String get stateReadingTitle;

  /// Hint above the page while it is pulled down far enough for a quick check for new messages. Pulling further re-reads every message.
  ///
  /// In en, this message translates to:
  /// **'Pull more to re-read everything'**
  String get refreshPullMore;

  /// Hint above the page once it is pulled far enough that letting go re-reads every message.
  ///
  /// In en, this message translates to:
  /// **'Release to re-read everything'**
  String get refreshReleaseHard;

  /// Said once by the screen reader when the thin progress line at the top of the app appears while Fincy reads new messages.
  ///
  /// In en, this message translates to:
  /// **'Updating'**
  String get readGlowUpdating;

  /// Explains why a total is not shown yet.
  ///
  /// In en, this message translates to:
  /// **'Totals appear when Fincy has read them all.'**
  String get stateReadingMessage;

  /// No description provided for @stateLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'One moment'**
  String get stateLoadingTitle;

  /// Title when the phone has no connection.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get stateOfflineTitle;

  /// Message when the phone has no connection.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet and try again.'**
  String get stateOfflineMessage;

  /// Title when the phone is online but the server fails or times out.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach Fincy'**
  String get stateUnreachableTitle;

  /// Message when the server does not answer.
  ///
  /// In en, this message translates to:
  /// **'Fincy\'s servers aren\'t answering. Try again in a little while.'**
  String get stateUnreachableMessage;

  /// Button that retries a failed load.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get stateRetry;

  /// Status after a purchase or restore failed because the phone is offline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect to the internet and try again.'**
  String get paywallOffline;

  /// Note on the paywall when Premium was held but the offline grace ended before it could be confirmed.
  ///
  /// In en, this message translates to:
  /// **'Fincy can\'t confirm your Premium right now. Connect to the internet to check.'**
  String get paywallUnconfirmed;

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

  /// Spending pies: button under the selected slice that opens the payments it sums.
  ///
  /// In en, this message translates to:
  /// **'See payments'**
  String get insightsSeePayments;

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

  /// Small label on the Free side of the locked-card comparison.
  ///
  /// In en, this message translates to:
  /// **'Free shows'**
  String get premiumFreeShows;

  /// Small label on the Premium side of the locked-card comparison.
  ///
  /// In en, this message translates to:
  /// **'Premium shows'**
  String get premiumPremiumShows;

  /// How much history Free shows on Trends.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get trendsCompareFree;

  /// How much history Premium shows on Trends.
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get trendsComparePremium;

  /// Locked card benefit on Trends.
  ///
  /// In en, this message translates to:
  /// **'See a year of spending and your cash flow month by month.'**
  String get trendsLockedBenefit;

  /// Locked card title on the Year view and Profile.
  ///
  /// In en, this message translates to:
  /// **'Your year is on Premium'**
  String get yearLockedTitle;

  /// Locked card benefit on the Year view and Profile.
  ///
  /// In en, this message translates to:
  /// **'See each day of the last 7 months, under or over budget.'**
  String get yearLockedBenefit;

  /// Locked card title on Export data.
  ///
  /// In en, this message translates to:
  /// **'Export is on Premium'**
  String get exportLockedTitle;

  /// Locked card benefit on Export data.
  ///
  /// In en, this message translates to:
  /// **'Save your whole ledger as a CSV file for a spreadsheet.'**
  String get exportLockedBenefit;

  /// Caption in the middle of the Trends rings.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get trendsSpentInYear;

  /// Title of the monthly bar card.
  ///
  /// In en, this message translates to:
  /// **'Spent each month'**
  String get trendsEachMonth;

  /// Spoken label of the monthly line chart
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Spent this month} other{Spent each month for the last {count} months}}'**
  String trendsBarsLabel(int count);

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

  /// Trends: label when more was spent than received this month.
  ///
  /// In en, this message translates to:
  /// **'Overspent'**
  String get trendsOverspent;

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

  /// Trends title when the last 12 months have no payments.
  ///
  /// In en, this message translates to:
  /// **'No spending to chart yet'**
  String get trendsEmptyTitle;

  /// Trends message when the last 12 months have no payments.
  ///
  /// In en, this message translates to:
  /// **'Your months fill in here as Fincy finds your payments.'**
  String get trendsEmptyMessage;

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
  /// **'{count, plural, =1{1 recurring payment found} other{{count} recurring payments found}}'**
  String recurringFound(int count);

  /// Row subtitle: when the payment is expected.
  ///
  /// In en, this message translates to:
  /// **'Next {date}'**
  String recurringNext(String date);

  /// Recurring row whose next date has passed.
  ///
  /// In en, this message translates to:
  /// **'Expected {date}'**
  String recurringExpected(String date);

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

  /// Splits: New split
  ///
  /// In en, this message translates to:
  /// **'New split'**
  String get splitsAdd;

  /// Splits: Loading your splits
  ///
  /// In en, this message translates to:
  /// **'Loading your splits'**
  String get splitsLoading;

  /// Under the Splits totals when the server's balances could not be loaded.
  ///
  /// In en, this message translates to:
  /// **'The list below has only people not on Fincy yet.'**
  String get splitsDeviceOnlyNote;

  /// On the new-split screen when the server's people could not be loaded.
  ///
  /// In en, this message translates to:
  /// **'Splits can\'t be saved until Fincy\'s server answers.'**
  String get splitsDeviceOnlyPeople;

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

  /// Splits header: what friends owe you
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get splitsOwedToYou;

  /// Splits header: what you paid for others this month
  ///
  /// In en, this message translates to:
  /// **'Lent this month'**
  String get splitsLentThisMonth;

  /// Home chip: what friends owe you in total
  ///
  /// In en, this message translates to:
  /// **'Owed to you {amount}'**
  String homeOwedToYou(String amount);

  /// Splits: You owe
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get splitsYouOwe;

  /// Splits tab: the line under Groups while the user has no groups.
  ///
  /// In en, this message translates to:
  /// **'Make a group for trips, flats or anything you share.'**
  String get splitsGroupsEmpty;

  /// Splits: Groups
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get splitsGroups;

  /// Splits hero: the label over the net figure.
  ///
  /// In en, this message translates to:
  /// **'Net with you'**
  String get splitsNetWithYou;

  /// Splits Groups row: what you get back in the group.
  ///
  /// In en, this message translates to:
  /// **'You get back {amount}'**
  String splitsYouGetBack(String amount);

  /// Splits Groups row: what you owe in the group.
  ///
  /// In en, this message translates to:
  /// **'You owe {amount}'**
  String splitsGroupYouOwe(String amount);

  /// Splits Groups row: nothing owed either way in the group.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get splitsGroupSettled;

  /// Splits tab: the second tab, one row per person with where the balance comes from.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get splitsOverview;

  /// Splits Overview tab: shown when there are no people to list.
  ///
  /// In en, this message translates to:
  /// **'No one owes anything yet. Split a bill and it shows here.'**
  String get splitsOverviewEmpty;

  /// Splits Overview: the breakdown line of a person who is not on Fincy yet.
  ///
  /// In en, this message translates to:
  /// **'Only on your phone'**
  String get splitsOnlyOnPhone;

  /// Person page: tag on a split outside any group
  ///
  /// In en, this message translates to:
  /// **'Just you two'**
  String get splitsJustYouTwo;

  /// Splits Overview: a breakdown line for a group that no longer exists.
  ///
  /// In en, this message translates to:
  /// **'Deleted group'**
  String get splitsDeletedGroup;

  /// Splits Overview: one breakdown line, a group or one-to-one label and a signed amount.
  ///
  /// In en, this message translates to:
  /// **'{label} · {amount}'**
  String splitsPartLine(String label, String amount);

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

  /// Splits: Owes you
  ///
  /// In en, this message translates to:
  /// **'Owes you'**
  String get splitsOwesYou;

  /// History row: the user lent this
  ///
  /// In en, this message translates to:
  /// **'You lent'**
  String get splitsRowLent;

  /// History row: the user borrowed this
  ///
  /// In en, this message translates to:
  /// **'You borrowed'**
  String get splitsRowBorrowed;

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

  /// Splits: an expense's line, what was paid and who added it, on an expense its adder is not part of
  ///
  /// In en, this message translates to:
  /// **'{paid} · Added by {name}'**
  String splitsPaidAddedBy(String paid, String name);

  /// Splits: an expense's line when the user added it and is not part of it
  ///
  /// In en, this message translates to:
  /// **'{paid} · Added by you'**
  String splitsPaidAddedByYou(String paid);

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
  /// **'Add a split'**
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

  /// Person page: the history read failed
  ///
  /// In en, this message translates to:
  /// **'Could not load the history.'**
  String get splitsHistoryFailed;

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

  /// Nothing owed with a person in this group
  ///
  /// In en, this message translates to:
  /// **'You are settled up with {name} in this group.'**
  String splitsSettledInGroup(String name);

  /// Splits: debts with this person in different groups add up to zero but are still open.
  ///
  /// In en, this message translates to:
  /// **'Balances with {name} cancel out.'**
  String splitsCancelOut(String name);

  /// Totals that are zero while someone still owes
  ///
  /// In en, this message translates to:
  /// **'Balances cancel out'**
  String get splitsBalancesCancelOut;

  /// Settle up: shown instead of Paying or Receiving when balances cancel out.
  ///
  /// In en, this message translates to:
  /// **'No money moves'**
  String get splitsNoMoney;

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

  /// Settle up: button closing balances that cancel out.
  ///
  /// In en, this message translates to:
  /// **'Mark as settled'**
  String get splitsMarkSettled;

  /// Splits: I already paid
  ///
  /// In en, this message translates to:
  /// **'Record a payment I made'**
  String get splitsRecordPaid;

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

  /// Splits: Add person
  ///
  /// In en, this message translates to:
  /// **'Add person'**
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

  /// A number that is not an Indian mobile number
  ///
  /// In en, this message translates to:
  /// **'Enter a valid Indian mobile number.'**
  String get addPersonBadNumber;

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

  /// Splits page: a row's note when someone else paid the bill, naming the payer.
  ///
  /// In en, this message translates to:
  /// **'Owes {name}'**
  String splitsOwesPerson(String name);

  /// No description provided for @splitsWaitNth.
  ///
  /// In en, this message translates to:
  /// **'{n}th split today'**
  String splitsWaitNth(int n);

  /// No description provided for @splitsWaitThenSave.
  ///
  /// In en, this message translates to:
  /// **'Then save your split'**
  String get splitsWaitThenSave;

  /// No description provided for @splitsWaitThenPick.
  ///
  /// In en, this message translates to:
  /// **'Then you choose the payment'**
  String get splitsWaitThenPick;

  /// No description provided for @splitsWaitThenForm.
  ///
  /// In en, this message translates to:
  /// **'Then you fill in the split'**
  String get splitsWaitThenForm;

  /// No description provided for @splitsWaitChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a payment'**
  String get splitsWaitChoose;

  /// No description provided for @splitsWaitContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get splitsWaitContinue;

  /// No description provided for @splitsSkipWait.
  ///
  /// In en, this message translates to:
  /// **'Skip the wait with Premium'**
  String get splitsSkipWait;

  /// No description provided for @splitsSeePremium.
  ///
  /// In en, this message translates to:
  /// **'See Premium'**
  String get splitsSeePremium;

  /// No description provided for @splitsUnitHours.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get splitsUnitHours;

  /// No description provided for @splitsUnitMinutes.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get splitsUnitMinutes;

  /// No description provided for @splitsUnitSeconds.
  ///
  /// In en, this message translates to:
  /// **'s'**
  String get splitsUnitSeconds;

  /// No description provided for @splitsLimitLeft.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours and {minutes} minutes left'**
  String splitsLimitLeft(int hours, int minutes);

  /// No description provided for @splitsUseBoxes.
  ///
  /// In en, this message translates to:
  /// **'{used} of {total} splits used today'**
  String splitsUseBoxes(int used, int total);

  /// Splits: Save split
  ///
  /// In en, this message translates to:
  /// **'Save split'**
  String get splitsSave;

  /// Saving a split or settle-up again after editing the form: the first try had reached the server.
  ///
  /// In en, this message translates to:
  /// **'Your earlier try was saved. These changes were not.'**
  String get splitsAlreadySaved;

  /// The server refused a split, edit, delete or settle-up that would put someone who left the group in debt.
  ///
  /// In en, this message translates to:
  /// **'Nothing was changed: someone who left the group would owe money. Add them back to the group first.'**
  String get splitsLeftMemberOwes;

  /// The same refusal in a deleted group, where nobody can be added back.
  ///
  /// In en, this message translates to:
  /// **'Nothing was changed: the group is deleted, and someone in it would owe money.'**
  String get splitsDeletedGroupOwes;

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

  /// Split: others are picked but only the user has a share.
  ///
  /// In en, this message translates to:
  /// **'Give someone else a share of this split.'**
  String get splitsNeedOtherShare;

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
  /// **'Your first 3 went straight through. The 4th and 5th each wait 10 seconds.'**
  String get splitsWaitBody;

  /// Splits: {seconds, plural, =1{1 second to go} other{{seconds} seconds
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, =1{1 second to go} other{{seconds} seconds to go}}'**
  String splitsWaitSemantics(int seconds);

  /// Splits: Getting your place in the queue
  ///
  /// In en, this message translates to:
  /// **'Starting the countdown'**
  String get splitsWaitLoading;

  /// Splits: Could not start the countdown
  ///
  /// In en, this message translates to:
  /// **'Could not start the countdown'**
  String get splitsWaitErrorTitle;

  /// Splits: You've used today's free splits
  ///
  /// In en, this message translates to:
  /// **'You\'ve used all 5 splits today'**
  String get splitsLimitTitle;

  /// Splits: Free plan includes 3 splits a day, and 2 more after a short
  ///
  /// In en, this message translates to:
  /// **'New splits at 12 am, in'**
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

  /// New group: the group exists but an invite failed
  ///
  /// In en, this message translates to:
  /// **'The group was created, but not everyone was added. Try again.'**
  String get splitsGroupInviteFailed;

  /// Splits: Choose a category
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get splitsCategoryTitle;

  /// Re-verify screen title (account deletion step-up).
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you'**
  String get reverifyTitle;

  /// Re-verify screen: asks for the phone number.
  ///
  /// In en, this message translates to:
  /// **'Type the mobile number on your Fincy account. We send it a code to confirm it is you.'**
  String get reverifyBody;

  /// Re-verify screen: the masked number on the account.
  ///
  /// In en, this message translates to:
  /// **'The number on your account is {phone}.'**
  String reverifyHint(String phone);

  /// Re-verify screen: sends the code.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get reverifySend;

  /// Sign-in error: the phone's secure storage could not be read, so the app is not entered.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check this phone\'s data. Try again.'**
  String get signInErrorOwnerUnreadable;

  /// Home: shown once after another account's data was erased at sign-in.
  ///
  /// In en, this message translates to:
  /// **'A different account signed in, so the last account\'s data on this phone was cleared.'**
  String get signInDataCleared;

  /// Sign-in: reveals the invite code field.
  ///
  /// In en, this message translates to:
  /// **'Have an invite code?'**
  String get signInReferralToggle;

  /// Sign-in: invite code field label.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get signInReferralField;

  /// Sign-in: the invite code is not shaped like one.
  ///
  /// In en, this message translates to:
  /// **'That invite code does not look right. Check it, or clear the field.'**
  String get signInErrorReferral;

  /// Main button of the paywall when no free trial is on offer.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get paywallSubscribe;

  /// Delete account: Android subscription note.
  ///
  /// In en, this message translates to:
  /// **'You have a Premium subscription. Deleting your account cancels its renewal on Google Play.'**
  String get deleteSubscriptionAndroid;

  /// Delete account: iPhone subscription note.
  ///
  /// In en, this message translates to:
  /// **'You have a Premium subscription, and deleting your account does not cancel it. Cancel it in your App Store subscriptions first, or Apple keeps charging you.'**
  String get deleteSubscriptionIos;

  /// Delete account: opens the App Store subscriptions page.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get deleteManageSubscription;

  /// Splits: the server refused because the person shares no group with the user.
  ///
  /// In en, this message translates to:
  /// **'You can only split with people in a group with you or who accepted your request. Create a group to invite them.'**
  String get splitsNotConnected;

  /// Splits: opens the invite-code flow after not_connected.
  ///
  /// In en, this message translates to:
  /// **'Create a group'**
  String get splitsNotConnectedAction;

  /// Import screen: label under the count in the ring.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{message read} other{messages read}}'**
  String importMessagesRead(int count);

  /// Import screen: label of the payments tile.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{payment found} other{payments found}}'**
  String importPaymentsFound(int count);

  /// Import screen: label of the duplicates tile.
  ///
  /// In en, this message translates to:
  /// **'already saved'**
  String get importAlreadySaved;

  /// Import failed: the retry button while it runs.
  ///
  /// In en, this message translates to:
  /// **'Trying again'**
  String get importRetrying;

  /// Import failed: shown again after a retry fails.
  ///
  /// In en, this message translates to:
  /// **'Still couldn\'t read your messages'**
  String get importStillFailed;

  /// Import failed: the repeated failure line with the clock time of the attempt.
  ///
  /// In en, this message translates to:
  /// **'{message} · {time}'**
  String importStillFailedAt(String message, String time);

  /// SMS access off: heading of what still works.
  ///
  /// In en, this message translates to:
  /// **'Still works without SMS'**
  String get importStillWorks;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Add payments yourself'**
  String get importWorksAdd;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Cash and card, in a few taps.'**
  String get importWorksAddBody;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Split with friends'**
  String get importWorksSplit;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Groups and balances as usual.'**
  String get importWorksSplitBody;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get importWorksBudgets;

  /// SMS access off: what still works.
  ///
  /// In en, this message translates to:
  /// **'Set limits and track them.'**
  String get importWorksBudgetsBody;

  /// No description provided for @profileMoodUnder.
  ///
  /// In en, this message translates to:
  /// **'Calm month. You\'re {amount} under budget.'**
  String profileMoodUnder(String amount);

  /// Profile line when this month spend equals the budget.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used your whole budget this month.'**
  String get profileMoodSpent;

  /// No description provided for @profileMoodOver.
  ///
  /// In en, this message translates to:
  /// **'You\'re {amount} over budget this month.'**
  String profileMoodOver(String amount);

  /// No description provided for @profileMoodStarting.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads your money mood after a full month with money in and at least 5 payments.'**
  String get profileMoodStarting;

  /// No description provided for @profileMoodSaver.
  ///
  /// In en, this message translates to:
  /// **'You kept a good share of what came in last month.'**
  String get profileMoodSaver;

  /// No description provided for @profileMoodBalanced.
  ///
  /// In en, this message translates to:
  /// **'Money in and money out were close last month.'**
  String get profileMoodBalanced;

  /// No description provided for @profileMoodTight.
  ///
  /// In en, this message translates to:
  /// **'Last month was tight: most of what came in went out.'**
  String get profileMoodTight;

  /// No description provided for @profileMoodOver2.
  ///
  /// In en, this message translates to:
  /// **'You spent more than came in last month.'**
  String get profileMoodOver2;

  /// No description provided for @profileYearHead.
  ///
  /// In en, this message translates to:
  /// **'Month by month'**
  String get profileYearHead;

  /// No description provided for @profileYearHint.
  ///
  /// In en, this message translates to:
  /// **'Spend vs budget'**
  String get profileYearHint;

  /// No description provided for @profileYearStripLabel.
  ///
  /// In en, this message translates to:
  /// **'Your spending month by month against your budget. {spent} this month of {budget}.'**
  String profileYearStripLabel(String spent, String budget);

  /// No description provided for @profileYearSpent.
  ///
  /// In en, this message translates to:
  /// **'{amount} this month'**
  String profileYearSpent(String amount);

  /// No description provided for @profileYearBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget {amount}'**
  String profileYearBudget(String amount);

  /// No description provided for @profileMilestonesHead.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get profileMilestonesHead;

  /// No description provided for @profileMilestonesCount.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String profileMilestonesCount(int done, int total);

  /// No description provided for @rulesHead.
  ///
  /// In en, this message translates to:
  /// **'What Fincy learned'**
  String get rulesHead;

  /// No description provided for @rulesFromYou.
  ///
  /// In en, this message translates to:
  /// **'{count} from you'**
  String rulesFromYou(int count);

  /// No description provided for @rulesSharedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} shared'**
  String rulesSharedCount(int count);

  /// No description provided for @rulesLearnedYou.
  ///
  /// In en, this message translates to:
  /// **'Learned from you'**
  String get rulesLearnedYou;

  /// No description provided for @rulesLearnedShared.
  ///
  /// In en, this message translates to:
  /// **'Shared by other Fincy users'**
  String get rulesLearnedShared;

  /// No description provided for @rulesEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Change category for {pattern}'**
  String rulesEditTooltip(String pattern);

  /// No description provided for @rulesRemoveLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get rulesRemoveLabel;

  /// No description provided for @rulesEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Move {pattern} to'**
  String rulesEditTitle(String pattern);

  /// No description provided for @inviteShare.
  ///
  /// In en, this message translates to:
  /// **'Share invite'**
  String get inviteShare;

  /// No description provided for @inviteShareText.
  ///
  /// In en, this message translates to:
  /// **'Join me on Fincy and we both get 30 days of Premium. Use my code {code}.'**
  String inviteShareText(String code);

  /// No description provided for @upiSelfNote.
  ///
  /// In en, this message translates to:
  /// **'Payments between your own IDs are self-transfers, not spending.'**
  String get upiSelfNote;

  /// No description provided for @languagePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get languagePreview;

  /// No description provided for @inviteOneMonth.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get inviteOneMonth;

  /// No description provided for @notificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads payment notifications only when you allow it in your phone settings.'**
  String get notificationsBody;

  /// No description provided for @exportSectionBody.
  ///
  /// In en, this message translates to:
  /// **'Data export is coming in a later update.'**
  String get exportSectionBody;

  /// Insights card: how many slices the ring has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}}'**
  String insightsSliceCount(int count);

  /// How many payers the Received pies hold.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payer} other{{count} payers}}'**
  String insightsPayerCount(int count);

  /// Spoken label of one Insights slice row.
  ///
  /// In en, this message translates to:
  /// **'{name}, {percent} percent, {amount}'**
  String insightsSliceLabel(String name, int percent, String amount);

  /// Title of the manual expense screen.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get addTitle;

  /// Title of the manual screen when it adds money received.
  ///
  /// In en, this message translates to:
  /// **'Add money received'**
  String get addTitleReceived;

  /// Add screen switch: money that went out.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get addSpent;

  /// Add screen switch: money that came in.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get addReceived;

  /// Spoken label of the date row on the Add screen.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get addDate;

  /// Add screen date row when the entry is dated today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get addToday;

  /// Confirmation after saving money received.
  ///
  /// In en, this message translates to:
  /// **'Added {amount} received'**
  String addSavedReceived(String amount);

  /// Spoken label of the amount typed on the Add screen.
  ///
  /// In en, this message translates to:
  /// **'Amount in rupees'**
  String get addAmountLabel;

  /// Spoken value of the typed amount.
  ///
  /// In en, this message translates to:
  /// **'{amount} rupees'**
  String addAmountValue(String amount);

  /// Spoken label of the category chips on the Add screen.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get addCategoryLabel;

  /// Keypad delete key.
  ///
  /// In en, this message translates to:
  /// **'Delete last digit'**
  String get addBackspace;

  /// Saves the typed expense.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get addSave;

  /// Save button while the expense is written.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get addSaving;

  /// Confirmation after saving an expense.
  ///
  /// In en, this message translates to:
  /// **'Added {amount}'**
  String addSaved(String amount);

  /// Shown when writing the expense failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this. Try again.'**
  String get addSaveFailed;

  /// Add form button that opens the optional name and note.
  ///
  /// In en, this message translates to:
  /// **'Add name or note'**
  String get addDetails;

  /// The same button once only a note was given.
  ///
  /// In en, this message translates to:
  /// **'Note added'**
  String get addNoteAdded;

  /// Title of the sheet with the optional name and note.
  ///
  /// In en, this message translates to:
  /// **'Name and note'**
  String get addDetailsTitle;

  /// Field label: what the entry is called.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get addNameLabel;

  /// Field label: a note on the entry.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get addNoteLabel;

  /// Closes the name and note sheet, keeping what was typed.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get addDetailsDone;

  /// Detail row label for the note on a hand-added entry.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get txnNote;

  /// A payment Fincy added for the part of the user's split share paid some other way than the bank payment: its card on the detail page, its source, and its name when the payment named no payee.
  ///
  /// In en, this message translates to:
  /// **'Cash part of a split'**
  String get txnCashPart;

  /// Category sheet note on the cash part of a split: its category is the split payment's.
  ///
  /// In en, this message translates to:
  /// **'This also changes the split payment it is part of.'**
  String get txnCategorySheetNoteCashPart;

  /// Detail row value for a payment added from a bank statement.
  ///
  /// In en, this message translates to:
  /// **'Bank statement'**
  String get sourceStatement;

  /// Detail row value for an expense typed in by hand.
  ///
  /// In en, this message translates to:
  /// **'Added by you'**
  String get txnSourceManual;

  /// Confirmation after changing a payee's category.
  ///
  /// In en, this message translates to:
  /// **'Saved. Payments to {payee} are now {category}.'**
  String txnCategoryChanged(String payee, String category);

  /// Shown when saving the category rule failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the category. Try again.'**
  String get txnCategoryFailed;

  /// Note on the category sheet.
  ///
  /// In en, this message translates to:
  /// **'Every payment to {payee} will use the category you pick from now on.'**
  String txnCategorySheetNote(String payee);

  /// Note on the category sheet of a received payment: Fincy learns the payer from one choice.
  ///
  /// In en, this message translates to:
  /// **'Next time {payee} pays you, Fincy sorts it the same way.'**
  String txnCategorySheetNoteIncome(String payee);

  /// Import screen, finished: heading of the closing card.
  ///
  /// In en, this message translates to:
  /// **'You\'re all set'**
  String get importDoneHead;

  /// Import screen, finished: line of the closing card.
  ///
  /// In en, this message translates to:
  /// **'Your payments are ready. Welcome to Fincy.'**
  String get importDoneBody;

  /// Insights detail row: the lit slice's share of the month.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of {month}'**
  String insightsShareOfMonth(int percent, String month);

  /// Insights detail row: change against last month (short month name), after an arrow.
  ///
  /// In en, this message translates to:
  /// **'{percent}% vs same days of {month}'**
  String insightsChange(int percent, String month);

  /// Insights detail row: the slice had nothing last month (short month name).
  ///
  /// In en, this message translates to:
  /// **'Nothing in the same days of {month}'**
  String insightsChangeNone(String month);

  /// Spoken change: more than last month (full month name).
  ///
  /// In en, this message translates to:
  /// **'Up {percent} percent on the same days of {month}'**
  String insightsChangeUp(int percent, String month);

  /// Spoken change: less than last month (full month name).
  ///
  /// In en, this message translates to:
  /// **'Down {percent} percent on the same days of {month}'**
  String insightsChangeDown(int percent, String month);

  /// Spoken change: about the same as last month (full month name).
  ///
  /// In en, this message translates to:
  /// **'Level with the same days of {month}'**
  String insightsChangeSame(String month);

  /// Spoken name of the Insights pie cluster on the Spent tab.
  ///
  /// In en, this message translates to:
  /// **'Spending by category'**
  String get insightsPiesSpent;

  /// Spoken name of the Insights pie cluster on the Received tab.
  ///
  /// In en, this message translates to:
  /// **'Income by payer'**
  String get insightsPiesReceived;

  /// Title of the supported-banks step in the first run.
  ///
  /// In en, this message translates to:
  /// **'Make sure your bank is listed'**
  String get banksSupportedTitle;

  /// Subtitle of the supported-banks step.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads messages from these. Search for yours.'**
  String get banksSupportedBody;

  /// Profile row and screen title for the list of banks Fincy can read.
  ///
  /// In en, this message translates to:
  /// **'Supported banks'**
  String get banksSupportedRow;

  /// Hint of the search field on the supported-banks screen.
  ///
  /// In en, this message translates to:
  /// **'Search banks'**
  String get banksSearchHint;

  /// Button that ends the supported-banks step.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get banksContinue;

  /// Heading over the banks whose messages were found in the inbox.
  ///
  /// In en, this message translates to:
  /// **'Found on your phone'**
  String get banksFoundOnPhone;

  /// Spoken label of a bank row that has a tick.
  ///
  /// In en, this message translates to:
  /// **'{bank}, found on your phone'**
  String banksFoundTick(String bank);

  /// Shown when the inbox has bank-like senders that no bank covers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{We saw messages from 1 sender we can\'t read yet.} other{We saw messages from {count} senders we can\'t read yet.}}'**
  String banksUnread(int count);

  /// Button on the unread-senders card; opens the request sheet.
  ///
  /// In en, this message translates to:
  /// **'Request your bank'**
  String get banksRequestUnread;

  /// Button that opens the sheet to request a bank.
  ///
  /// In en, this message translates to:
  /// **'My bank isn\'t listed'**
  String get banksRequest;

  /// Label and hint of the bank name field in the request sheet.
  ///
  /// In en, this message translates to:
  /// **'Bank name'**
  String get banksRequestField;

  /// Button that sends the bank request.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get banksRequestSend;

  /// Shown after a bank request was sent.
  ///
  /// In en, this message translates to:
  /// **'Thanks. We\'ll add {bank} soon.'**
  String banksRequestSent(String bank);

  /// Button that closes the request sheet after it was sent.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get banksRequestDone;

  /// Shown when the bank request could not be sent.
  ///
  /// In en, this message translates to:
  /// **'Could not send. Try again when you\'re online.'**
  String get banksRequestFailed;

  /// Empty state title when the search finds no bank.
  ///
  /// In en, this message translates to:
  /// **'No bank matches'**
  String get banksNoMatchTitle;

  /// Empty state message when the search finds no bank.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling, or tell us which bank to add.'**
  String get banksNoMatchBody;

  /// Group heading for banks.
  ///
  /// In en, this message translates to:
  /// **'Banks'**
  String get banksKindBank;

  /// Group heading for small finance banks.
  ///
  /// In en, this message translates to:
  /// **'Small finance banks'**
  String get banksKindSmallFinance;

  /// Group heading for payments banks.
  ///
  /// In en, this message translates to:
  /// **'Payments banks'**
  String get banksKindPayments;

  /// Group heading for wallets.
  ///
  /// In en, this message translates to:
  /// **'Wallets'**
  String get banksKindWallet;

  /// Group heading for card issuers.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get banksKindCard;

  /// Label of a payment between your own accounts.
  ///
  /// In en, this message translates to:
  /// **'Self-transfer'**
  String get txnSelfTransfer;

  /// Label of a credit card bill payment.
  ///
  /// In en, this message translates to:
  /// **'Card bill'**
  String get txnCardBill;

  /// More sheet: undo a self-transfer.
  ///
  /// In en, this message translates to:
  /// **'Not a self-transfer'**
  String get txnNotTransfer;

  /// Action on a card bill: it is an ordinary payment.
  ///
  /// In en, this message translates to:
  /// **'Not a card bill'**
  String get txnNotCardBill;

  /// More sheet: mark a payment as a self-transfer.
  ///
  /// In en, this message translates to:
  /// **'Mark as self-transfer'**
  String get txnMarkTransfer;

  /// Detail note on a payment read by the generic fallback.
  ///
  /// In en, this message translates to:
  /// **'Fincy isn\'t sure it read this right'**
  String get txnUnsure;

  /// Button: confirm a guessed payment is right.
  ///
  /// In en, this message translates to:
  /// **'Looks right'**
  String get txnLooksRight;

  /// Unsure card on a held guess that read as a debit: says the read direction in words, so it is not by colour alone.
  ///
  /// In en, this message translates to:
  /// **'Fincy read this as money spent: {amount} to {payee}.'**
  String txnHeldSpent(String amount, String payee);

  /// A held guess of money spent that names no payee.
  ///
  /// In en, this message translates to:
  /// **'Fincy read this as money spent: {amount}.'**
  String txnHeldSpentNoPayee(String amount);

  /// Unsure card on a held guess that read as a credit.
  ///
  /// In en, this message translates to:
  /// **'Fincy read this as money received: {amount} from {payee}.'**
  String txnHeldReceived(String amount, String payee);

  /// A held guess of money received that names no payer.
  ///
  /// In en, this message translates to:
  /// **'Fincy read this as money received: {amount}.'**
  String txnHeldReceivedNoPayee(String amount);

  /// Button on a held guess read as a debit: confirm it and count it as spend.
  ///
  /// In en, this message translates to:
  /// **'Yes, I spent this'**
  String get txnYesSpent;

  /// Button on a held guess read as a credit: confirm it and count it as income.
  ///
  /// In en, this message translates to:
  /// **'Yes, I received this'**
  String get txnYesReceived;

  /// Confirmation after fixing the category of a held guess: the read is also confirmed, so it joins the totals.
  ///
  /// In en, this message translates to:
  /// **'Saved. This payment is now {category} and counted in your totals.'**
  String txnCategoryChangedCounted(String category);

  /// Button on an unsure payment, and the label of an excluded one: it is not a payment and stays out of the totals.
  ///
  /// In en, this message translates to:
  /// **'Not a payment'**
  String get txnNotPayment;

  /// Detail note on a message the user said is not a payment.
  ///
  /// In en, this message translates to:
  /// **'Fincy leaves this out of your totals.'**
  String get txnNotPaymentNote;

  /// Button: count the message as a payment again.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get txnNotPaymentUndo;

  /// Button on an unsure payment: open the category sheet.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get txnFix;

  /// Home hero note: payments this month Fincy is not sure about.
  ///
  /// In en, this message translates to:
  /// **'{count} unsure'**
  String heroUnsure(int count);

  /// Detail: why the category, from a known merchant.
  ///
  /// In en, this message translates to:
  /// **'{merchant} · {category}'**
  String txnWhyMerchant(String merchant, String category);

  /// Detail: why the category, from a confirmed pattern.
  ///
  /// In en, this message translates to:
  /// **'Matches your {pattern}'**
  String txnWhyPattern(String pattern);

  /// Detail: why the category, from the QR the user scanned before paying.
  ///
  /// In en, this message translates to:
  /// **'From your scan · {category}'**
  String txnWhyScan(String category);

  /// Detail: why the category, from the user rule.
  ///
  /// In en, this message translates to:
  /// **'Your rule'**
  String get txnWhyRule;

  /// Detail: why the category, from a word in the payee's name (a shop word or a word of the user's own category).
  ///
  /// In en, this message translates to:
  /// **'Sorted from the shop\'s name'**
  String get txnWhyName;

  /// Detail: why the income category of a received payment, from the words of the message or the payer's name.
  ///
  /// In en, this message translates to:
  /// **'Sorted from the payment\'s wording'**
  String get txnWhyIncomeWording;

  /// Detail: why the category, learned from the user's own sorting of payees with the same word in their name.
  ///
  /// In en, this message translates to:
  /// **'Like other payees you put in {category}'**
  String txnWhyLearned(String category);

  /// Category sheet scope: only this payment.
  ///
  /// In en, this message translates to:
  /// **'Just this payment'**
  String get txnCategoryJustThis;

  /// Category sheet scope: every payment to the payee.
  ///
  /// In en, this message translates to:
  /// **'Always for {payee}'**
  String txnCategoryAlways(String payee);

  /// Category sheet note for the this-payment scope.
  ///
  /// In en, this message translates to:
  /// **'Only this payment changes. Others to the same payee keep their category.'**
  String get txnCategorySheetNoteOne;

  /// Category sheet note when the payment has neither a payee nor a UPI ID.
  ///
  /// In en, this message translates to:
  /// **'This payment has no payee, so only this payment changes.'**
  String get txnCategorySheetNoteNoPayee;

  /// Note in the category sheet for a hand-added entry.
  ///
  /// In en, this message translates to:
  /// **'You added this yourself, so only this entry changes.'**
  String get txnCategorySheetNoteManual;

  /// Confirmation after changing one payment category.
  ///
  /// In en, this message translates to:
  /// **'Saved. This payment is now {category}.'**
  String txnCategoryChangedOne(String category);

  /// Small marker on a transaction row Fincy is not sure it read right.
  ///
  /// In en, this message translates to:
  /// **'Unsure'**
  String get txnRowUnsure;

  /// Chip on the transactions list when a Compare link filters by several categories.
  ///
  /// In en, this message translates to:
  /// **'{count} categories'**
  String transactionsCategoriesChip(int count);

  /// Chip on the transactions list when a Received slice link limits the list to some payers.
  ///
  /// In en, this message translates to:
  /// **'Selected payers'**
  String get transactionsPayersChip;

  /// Chip on the transactions list when a card link limits the list to the payments behind it and gives no card name.
  ///
  /// In en, this message translates to:
  /// **'Selected payments'**
  String get transactionsSelectedChip;

  /// Chip on the transactions list when it shows only the payments waiting for review.
  ///
  /// In en, this message translates to:
  /// **'To review'**
  String get transactionsNeedsReviewChip;

  /// Filter pill: only payments Fincy is unsure about.
  ///
  /// In en, this message translates to:
  /// **'Unsure'**
  String get transactionsUnsureOnly;

  /// Shown when saving a transfer or looks-right decision failed.
  ///
  /// In en, this message translates to:
  /// **'Could not save that. Try again.'**
  String get txnSaveFailed;

  /// Pattern name: rides in a window of the day, e.g. Weekday morning rides.
  ///
  /// In en, this message translates to:
  /// **'{days, select, weekday{Weekday} weekend{Weekend} daily{Daily} other{Regular}} {part, select, morning{morning} afternoon{afternoon} other{evening}} rides'**
  String patternTitleRides(String days, String part);

  /// Pattern name: the same person paid again and again (payee unknown).
  ///
  /// In en, this message translates to:
  /// **'Regular payments'**
  String get patternTitleRegularPayee;

  /// Pattern name: the same person paid again and again.
  ///
  /// In en, this message translates to:
  /// **'Regular payments to {payee}'**
  String patternTitleRegularPayeeNamed(String payee);

  /// Pattern name: a payment that repeats every month (payee unknown).
  ///
  /// In en, this message translates to:
  /// **'Recurring payments'**
  String get patternTitleRecurring;

  /// Pattern name: a payment that repeats every month.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments to {payee}'**
  String patternTitleRecurringNamed(String payee);

  /// Pattern name: food delivery habit.
  ///
  /// In en, this message translates to:
  /// **'Food delivery'**
  String get patternTitleFoodDelivery;

  /// Pattern name: quick-commerce habit.
  ///
  /// In en, this message translates to:
  /// **'Quick delivery'**
  String get patternTitleQuickCommerce;

  /// Pattern name: spending by time of day.
  ///
  /// In en, this message translates to:
  /// **'Daily routine'**
  String get patternTitleDayParts;

  /// Pattern facts: how many payments, the usual amounts and the hours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} payment} other{{count} payments}} · usually {range} · {hours}'**
  String patternFactsPayments(int count, String range, String hours);

  /// Pattern facts: a recurring payment's count and usual amounts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} payment} other{{count} payments}} · usually {range}'**
  String patternFactsRecurring(int count, String range);

  /// Pattern facts: food orders a week and the busiest hours.
  ///
  /// In en, this message translates to:
  /// **'Food delivery: {orders} {unit, select, one{order} other{orders}} a week, mostly {hours}'**
  String patternFactsFood(String orders, String unit, String hours);

  /// Pattern facts: quick-delivery orders a week and the usual basket.
  ///
  /// In en, this message translates to:
  /// **'Quick delivery: {orders} {unit, select, one{order} other{orders}} a week, usually {amount} each'**
  String patternFactsQuick(String orders, String unit, String amount);

  /// Pattern facts: the busiest part of the day and the weekend share.
  ///
  /// In en, this message translates to:
  /// **'Most of your spending is in the {part, select, morning{morning} afternoon{afternoon} evening{evening} other{night}}: {percent}% of it. {weekend}% falls on weekends.'**
  String patternFactsDayParts(String part, int percent, int weekend);

  /// Insights: heading of the habits Fincy noticed.
  ///
  /// In en, this message translates to:
  /// **'Your patterns'**
  String get patternsTitle;

  /// Insights: patterns are loading.
  ///
  /// In en, this message translates to:
  /// **'Looking for your patterns'**
  String get patternsLoading;

  /// Insights: no habits found yet.
  ///
  /// In en, this message translates to:
  /// **'No patterns yet'**
  String get patternsEmptyTitle;

  /// Insights: why there are no patterns yet.
  ///
  /// In en, this message translates to:
  /// **'As you spend, Fincy learns your routines. When it spots one, it asks you here.'**
  String get patternsEmptyMessage;

  /// Insights: patterns failed to load.
  ///
  /// In en, this message translates to:
  /// **'Could not load your patterns'**
  String get patternsErrorTitle;

  /// Insights: patterns failed to load.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on this phone. Try again.'**
  String get patternsErrorMessage;

  /// Pattern card status: waiting for Yes or Not this.
  ///
  /// In en, this message translates to:
  /// **'Needs your OK'**
  String get patternStatusSuggested;

  /// Pattern card status: the pattern is applied.
  ///
  /// In en, this message translates to:
  /// **'Auto-categorising'**
  String get patternStatusConfirmed;

  /// Pattern card status: the pattern is no longer applied.
  ///
  /// In en, this message translates to:
  /// **'Turned off'**
  String get patternStatusOff;

  /// Pattern card: grey tag above the title when the category is known.
  ///
  /// In en, this message translates to:
  /// **'Detected · Goes to {category}'**
  String patternTagGoesTo(String category);

  /// Pattern card: grey tag above the title when there is no category yet.
  ///
  /// In en, this message translates to:
  /// **'Detected · {kind}'**
  String patternTagKind(String kind);

  /// Pattern card: what kind of pattern it is, in the tag.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, rides{Rides} regularPayee{Regular payee} recurring{Recurring} foodDelivery{Food delivery} quickCommerce{Quick delivery} other{Daily routine}}'**
  String patternKind(String kind);

  /// Pattern card readout label: how many payments.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get patternReadCount;

  /// Pattern card readout label: the usual amount range.
  ///
  /// In en, this message translates to:
  /// **'Typical'**
  String get patternReadTypical;

  /// Pattern card readout label: the one amount every payment had.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get patternReadAmount;

  /// Pattern card readout label: the hours of the day.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get patternReadWindow;

  /// Pattern card button: no category yet, so Yes opens the category list.
  ///
  /// In en, this message translates to:
  /// **'Pick category'**
  String get patternPickCategory;

  /// Pattern card: the seven weekday letters under the dots, Monday first. Exactly seven characters.
  ///
  /// In en, this message translates to:
  /// **'MTWTFSS'**
  String get patternWeekdayInitials;

  /// Pattern card button: apply this pattern.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get patternYes;

  /// Pattern card button: dismiss this pattern.
  ///
  /// In en, this message translates to:
  /// **'Not this'**
  String get patternNotThis;

  /// Pattern card button: stop applying this pattern.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get patternTurnOff;

  /// Insights: one line under the Your patterns heading.
  ///
  /// In en, this message translates to:
  /// **'Habits Fincy noticed on this phone. Confirm once and they sort themselves.'**
  String get patternsSubtitle;

  /// Your patterns: group of confirmed patterns that are applied.
  ///
  /// In en, this message translates to:
  /// **'Sorting automatically'**
  String get patternsGroupAuto;

  /// Your patterns: group of insight-only habits.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get patternsGroupHabits;

  /// Insights: opens the full list of patterns.
  ///
  /// In en, this message translates to:
  /// **'View all ›'**
  String get patternsViewAll;

  /// Pattern row: screen reader label of the Yes button when the category is known.
  ///
  /// In en, this message translates to:
  /// **'Yes, {category}'**
  String patternYesCategory(String category);

  /// Inbox: Fincy noticed a routine.
  ///
  /// In en, this message translates to:
  /// **'New pattern: {pattern}'**
  String inboxPatternTitle(String pattern);

  /// Inbox: what to do about a new pattern.
  ///
  /// In en, this message translates to:
  /// **'Open Insights to say yes or no.'**
  String get inboxPatternBody;

  /// No description provided for @notifyPatterns.
  ///
  /// In en, this message translates to:
  /// **'Your patterns'**
  String get notifyPatterns;

  /// No description provided for @notifyPatternsSub.
  ///
  /// In en, this message translates to:
  /// **'A routine Fincy wants you to confirm'**
  String get notifyPatternsSub;

  /// Settings, Notifications: switch title for push notifications about invites, splits and settlements.
  ///
  /// In en, this message translates to:
  /// **'Split updates'**
  String get notifySplits;

  /// Settings, Notifications: subtitle of the Split updates switch.
  ///
  /// In en, this message translates to:
  /// **'Invites, new splits and settlements from your people'**
  String get notifySplitsSub;

  /// Chooser action: open the UPI QR scanner.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay'**
  String get chooserScan;

  /// Settings row and section title for the optional QR scanner.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay'**
  String get settingsScan;

  /// Switch: turn the scanner on or off.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay'**
  String get settingsScanSwitch;

  /// Under the Scan to pay switch.
  ///
  /// In en, this message translates to:
  /// **'Shows Scan to pay on Home and lets the quick gestures open the scanner.'**
  String get settingsScanSwitchSub;

  /// Settings row that opens the gesture guide.
  ///
  /// In en, this message translates to:
  /// **'Set up a quick gesture'**
  String get settingsScanGuide;

  /// Under the gesture guide row.
  ///
  /// In en, this message translates to:
  /// **'Open the scanner with one press'**
  String get settingsScanGuideSub;

  /// Privacy note in the Scan to pay section.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads the QR code on your phone and hands the payment to your own UPI app. It never makes the payment and never sees your UPI PIN.'**
  String get settingsScanNote;

  /// Title of the sheet that asks which UPI app Scan to pay opens.
  ///
  /// In en, this message translates to:
  /// **'Pay with'**
  String get upiPickerTitle;

  /// Note under the UPI app list in the picker.
  ///
  /// In en, this message translates to:
  /// **'You can change this in Settings'**
  String get upiPickerNote;

  /// Settings row: the UPI app Scan to pay opens.
  ///
  /// In en, this message translates to:
  /// **'Default UPI app'**
  String get settingsScanApp;

  /// Under the default UPI app row while no app is chosen.
  ///
  /// In en, this message translates to:
  /// **'Ask on first scan'**
  String get settingsScanAppAsk;

  /// Shown when the Default UPI app row is tapped and the phone lists no UPI apps.
  ///
  /// In en, this message translates to:
  /// **'No UPI app found'**
  String get settingsScanAppNone;

  /// Title of the scanner screen.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay'**
  String get scanTitle;

  /// Hint under the camera view.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a UPI QR code. Your UPI app opens to pay.'**
  String get scanHint;

  /// Screen reader label of the torch button while it is off.
  ///
  /// In en, this message translates to:
  /// **'Turn torch on'**
  String get scanTorchOn;

  /// Screen reader label of the torch button while it is on.
  ///
  /// In en, this message translates to:
  /// **'Turn torch off'**
  String get scanTorchOff;

  /// Button: read a QR code from a saved picture.
  ///
  /// In en, this message translates to:
  /// **'Pick from gallery'**
  String get scanGallery;

  /// Message when the scanned code is not a UPI payment code.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a UPI QR'**
  String get scanNotUpi;

  /// Message when no UPI app could open the payment.
  ///
  /// In en, this message translates to:
  /// **'No UPI app found'**
  String get scanNoUpiApp;

  /// Message when the chosen picture has no QR code.
  ///
  /// In en, this message translates to:
  /// **'No QR code found in that picture'**
  String get scanNoCodeInPicture;

  /// Message when the chosen picture could not be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that picture'**
  String get scanGalleryFailed;

  /// Shown while the camera starts.
  ///
  /// In en, this message translates to:
  /// **'Starting the camera'**
  String get scanStarting;

  /// Title when the camera permission is denied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off'**
  String get scanPermissionTitle;

  /// Message when the camera permission is denied.
  ///
  /// In en, this message translates to:
  /// **'Fincy uses the camera only to read a UPI QR code. Nothing is saved or sent.'**
  String get scanPermissionMessage;

  /// Button: open the phone settings for Fincy.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get scanOpenSettings;

  /// Title when the camera failed to start.
  ///
  /// In en, this message translates to:
  /// **'The camera didn\'t start'**
  String get scanErrorTitle;

  /// Message when the camera failed to start.
  ///
  /// In en, this message translates to:
  /// **'Close other apps that use the camera, then try again.'**
  String get scanErrorMessage;

  /// Button: start the camera again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get scanRetry;

  /// Title of the scanner route while the feature is switched off.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay is off'**
  String get scanOffTitle;

  /// Message of the scanner route while the feature is switched off.
  ///
  /// In en, this message translates to:
  /// **'Turn it on to scan a UPI QR code with Fincy.'**
  String get scanOffMessage;

  /// Button: switch Scan to pay on.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get scanOffAction;

  /// Title of the gesture guide.
  ///
  /// In en, this message translates to:
  /// **'Quick gesture'**
  String get guideTitle;

  /// Intro of the gesture guide.
  ///
  /// In en, this message translates to:
  /// **'Pick the way that suits your phone. Each one opens the scanner straight away.'**
  String get guideIntro;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Samsung'**
  String get guideSamsungTitle;

  /// Gesture guide steps for Samsung phones.
  ///
  /// In en, this message translates to:
  /// **'Settings › Advanced features › Side button › Double press › Open app › Fincy › tap the gear › Scan to pay. (One UI 6 or older: it opens Fincy, and the scanner is one tap from Home.)'**
  String get guideSamsungBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Nothing'**
  String get guideNothingTitle;

  /// Gesture guide steps for Nothing phones.
  ///
  /// In en, this message translates to:
  /// **'Settings › System › Gestures › Double press power button › App shortcut › Scan to pay.'**
  String get guideNothingBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Pixel'**
  String get guidePixelTitle;

  /// Gesture guide steps for Pixel phones.
  ///
  /// In en, this message translates to:
  /// **'On a Pixel, double press of the power button can only open the camera or your wallet, so Fincy cannot use it. Use the Quick Settings tile or the Fincy home-screen widget instead.'**
  String get guidePixelBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Add the Fincy scan widget'**
  String get guideWidgetTitle;

  /// Gesture guide steps for the Android home-screen widget.
  ///
  /// In en, this message translates to:
  /// **'Long-press an empty spot on your home screen, tap Widgets, find Fincy and drag Scan to pay onto the screen.'**
  String get guideWidgetBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Quick Settings tile'**
  String get guideTileTitle;

  /// Gesture guide steps for the Quick Settings tile.
  ///
  /// In en, this message translates to:
  /// **'Add the Scan to pay tile: swipe down twice, tap the pencil, and drag it into your tiles.'**
  String get guideTileBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'Long-press the Fincy icon'**
  String get guideShortcutTitle;

  /// Gesture guide steps for the app shortcut.
  ///
  /// In en, this message translates to:
  /// **'Long-press the Fincy icon on your home screen or app list and tap Scan to pay.'**
  String get guideShortcutBody;

  /// Gesture guide section title.
  ///
  /// In en, this message translates to:
  /// **'iPhone'**
  String get guideIphoneTitle;

  /// Gesture guide steps for iPhone.
  ///
  /// In en, this message translates to:
  /// **'Settings › Accessibility › Touch › Back Tap, then pick the Scan to pay shortcut. Or set the Action button to Shortcuts › Scan to pay.'**
  String get guideIphoneBody;

  /// Title of the Compare screen.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get compareTitle;

  /// Compare tab: this month's days so far against the same days of last month.
  ///
  /// In en, this message translates to:
  /// **'Month so far'**
  String get compareTabMonthSoFar;

  /// Compare tab: this month so far against all of last month.
  ///
  /// In en, this message translates to:
  /// **'Full month'**
  String get compareTabFullMonth;

  /// Compare tab for the Premium periods.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get compareTabMore;

  /// Compare period chip (Premium).
  ///
  /// In en, this message translates to:
  /// **'3-month average'**
  String get comparePeriodAverage3;

  /// Compare period chip (Premium).
  ///
  /// In en, this message translates to:
  /// **'6-month average'**
  String get comparePeriodAverage6;

  /// Compare period chip (Premium).
  ///
  /// In en, this message translates to:
  /// **'Same month last year'**
  String get comparePeriodLastYear;

  /// Compare period chip (Premium): the user picks dates.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get comparePeriodCustom;

  /// Title of the date range picker for a custom Compare period.
  ///
  /// In en, this message translates to:
  /// **'Pick the dates'**
  String get compareCustomHelp;

  /// Title of the locked card on the More tab of Compare.
  ///
  /// In en, this message translates to:
  /// **'More ways to compare are on Premium'**
  String get compareLockedTitle;

  /// Benefit line of the locked card on the More tab of Compare.
  ///
  /// In en, this message translates to:
  /// **'Set this month against a 3 or 6-month average, the same month last year, or dates you pick.'**
  String get compareLockedBenefit;

  /// Free side of the comparison chips on the locked Compare card.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get compareChipFree;

  /// Premium side of the comparison chips on the locked Compare card.
  ///
  /// In en, this message translates to:
  /// **'Averages and dates'**
  String get compareChipPremium;

  /// Compare filter chip when no category is chosen.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get compareFilterCategories;

  /// Compare filter chip when payees are not narrowed.
  ///
  /// In en, this message translates to:
  /// **'People and shops'**
  String get compareFilterPayee;

  /// Compare filter chip when no bank is chosen.
  ///
  /// In en, this message translates to:
  /// **'All banks'**
  String get compareFilterBank;

  /// Compare filter chip when the payment method is not narrowed.
  ///
  /// In en, this message translates to:
  /// **'Any method'**
  String get compareFilterMethod;

  /// Compare payment method that is neither UPI nor card.
  ///
  /// In en, this message translates to:
  /// **'Other methods'**
  String get compareMethodOther;

  /// Compare filter chip when weekdays and weekends both count.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get compareFilterDay;

  /// Compare filter chip when every time of day counts.
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get compareFilterTime;

  /// Title of the category filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get compareSheetCategory;

  /// Title of the payee filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get compareSheetPayee;

  /// Title of the bank filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get compareSheetBank;

  /// Title of the payment method filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Paid with'**
  String get compareSheetMethod;

  /// Title of the weekday or weekend filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get compareSheetDay;

  /// Title of the time of day filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Time of day'**
  String get compareSheetTime;

  /// Filter choice: payments to people.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get comparePayeePeople;

  /// Filter choice: payments to shops.
  ///
  /// In en, this message translates to:
  /// **'Shops'**
  String get comparePayeeShops;

  /// Filter choice: Monday to Friday.
  ///
  /// In en, this message translates to:
  /// **'Weekdays'**
  String get compareDayWeekdays;

  /// Filter choice: Saturday and Sunday.
  ///
  /// In en, this message translates to:
  /// **'Weekends'**
  String get compareDayWeekends;

  /// Filter choice: time of day.
  ///
  /// In en, this message translates to:
  /// **'Morning, 6am to 12pm'**
  String get compareTimeMorning;

  /// Filter choice: time of day.
  ///
  /// In en, this message translates to:
  /// **'Afternoon, 12pm to 6pm'**
  String get compareTimeAfternoon;

  /// Filter choice: time of day.
  ///
  /// In en, this message translates to:
  /// **'Evening, 6pm to 12am'**
  String get compareTimeEvening;

  /// Filter choice: time of day.
  ///
  /// In en, this message translates to:
  /// **'Night, 12am to 6am'**
  String get compareTimeNight;

  /// Days of one month, for example 1–8 Dec.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to} {month}'**
  String compareRangeDays(String from, String to, String month);

  /// Dates in two months, for example 28 Nov – 5 Dec.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String compareRangeAcross(String from, String to);

  /// Label of this month's days so far, for example December so far.
  ///
  /// In en, this message translates to:
  /// **'{month} so far'**
  String compareSoFar(String month);

  /// Label of an average of several months.
  ///
  /// In en, this message translates to:
  /// **'{count}-month average'**
  String compareAverageLabel(String count);

  /// Under the change in the ring: what it is against.
  ///
  /// In en, this message translates to:
  /// **'vs {then}'**
  String compareRingVs(String then);

  /// Shown in the ring when the earlier period has no spending.
  ///
  /// In en, this message translates to:
  /// **'No earlier spending to compare'**
  String get compareNoEarlier;

  /// Spoken summary of the ring when spending went up.
  ///
  /// In en, this message translates to:
  /// **'{now} now, {percent} percent more than {then} before'**
  String compareRingUp(String now, String percent, String then);

  /// Spoken summary of the ring when spending went down.
  ///
  /// In en, this message translates to:
  /// **'{now} now, {percent} percent less than {then} before'**
  String compareRingDown(String now, String percent, String then);

  /// Spoken summary of the ring when spending is unchanged.
  ///
  /// In en, this message translates to:
  /// **'{now} now, the same as {then} before'**
  String compareRingSame(String now, String then);

  /// Spoken summary of the ring when the earlier period has no spending.
  ///
  /// In en, this message translates to:
  /// **'{now} now, with nothing to compare against before'**
  String compareRingNoThen(String now);

  /// Heading of the daily dot columns.
  ///
  /// In en, this message translates to:
  /// **'Day by day'**
  String get compareDayTitle;

  /// What one dot stands for in the daily columns.
  ///
  /// In en, this message translates to:
  /// **'each dot {amount}'**
  String compareDayDot(String amount);

  /// Spoken label of the daily dot columns.
  ///
  /// In en, this message translates to:
  /// **'Daily spend, this period and the earlier one'**
  String get compareDaySemantics;

  /// Heading of the category rows.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get compareCategoryTitle;

  /// Change shown for a category with no spending in the earlier period.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get compareNew;

  /// Amounts under a category row.
  ///
  /// In en, this message translates to:
  /// **'{now} now · {then} before'**
  String compareNowThen(String now, String then);

  /// Spoken label of a category row.
  ///
  /// In en, this message translates to:
  /// **'{category}, {change}, {now} now, {then} before'**
  String compareRowSemantics(
    String category,
    String change,
    String now,
    String then,
  );

  /// Empty state of Compare.
  ///
  /// In en, this message translates to:
  /// **'Nothing to compare yet'**
  String get compareEmptyTitle;

  /// Empty state of Compare: why.
  ///
  /// In en, this message translates to:
  /// **'There is no spending in either period with these filters.'**
  String get compareEmptyMessage;

  /// Compare empty state with no filter on.
  ///
  /// In en, this message translates to:
  /// **'There is no spending in either period.'**
  String get compareEmptyUnfilteredMessage;

  /// Empty state of Compare: no past month is covered in full, so there is no average.
  ///
  /// In en, this message translates to:
  /// **'An average needs a full month of payments before this one.'**
  String get compareAverageShortMessage;

  /// Loading message of Compare.
  ///
  /// In en, this message translates to:
  /// **'Comparing your spending'**
  String get compareLoading;

  /// Compare failed to load.
  ///
  /// In en, this message translates to:
  /// **'Could not compare your spending'**
  String get compareErrorTitle;

  /// Save more screen: title.
  ///
  /// In en, this message translates to:
  /// **'Save more'**
  String get saveTitle;

  /// Save more: small label over the monthly amount.
  ///
  /// In en, this message translates to:
  /// **'You could keep'**
  String get saveHeroLabel;

  /// Save more: after the monthly amount.
  ///
  /// In en, this message translates to:
  /// **'/ month'**
  String get saveHeroUnit;

  /// Save more: screen-reader label of the dot-matrix amount.
  ///
  /// In en, this message translates to:
  /// **'You could keep {amount} a month'**
  String saveHeroSemantics(String amount);

  /// Save more gauge: the savings rate now, under the rate with the tips.
  ///
  /// In en, this message translates to:
  /// **'from {percent}%'**
  String saveGaugeNow(int percent);

  /// Savings gauge: still overspending after the changes.
  ///
  /// In en, this message translates to:
  /// **'{percent}% over'**
  String saveGaugeOver(int percent);

  /// Savings gauge: overspend now, as a percent over income.
  ///
  /// In en, this message translates to:
  /// **'from {percent}% over'**
  String saveGaugeNowOver(int percent);

  /// Save more gauge: screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'Savings rate {now} percent now, {reach} percent with the changes'**
  String saveGaugeSemantics(int now, int reach);

  /// Save more: sentence beside the gauge.
  ///
  /// In en, this message translates to:
  /// **'Last month you kept {now}% of what you received. {count, plural, =1{One small change} other{{count} small changes}} from your own payments would take it to {reach}%.'**
  String saveGaugeText(int now, int count, int reach);

  /// Save more: sentence beside the gauge after an overspent month that stays overspent.
  ///
  /// In en, this message translates to:
  /// **'Last month you spent {over}% more than you received. {count, plural, =1{One small change} other{{count} small changes}} from your own payments would cut that to {reach}%.'**
  String saveGaugeTextCut(int over, int count, int reach);

  /// Save more: sentence beside the gauge after an overspent month the tips would turn round.
  ///
  /// In en, this message translates to:
  /// **'Last month you spent {over}% more than you received. {count, plural, =1{One small change} other{{count} small changes}} from your own payments would have you keeping {reach}%.'**
  String saveGaugeTextKeep(int over, int count, int reach);

  /// Save more tip: button that lists the payments behind the tip.
  ///
  /// In en, this message translates to:
  /// **'See the payments'**
  String get saveSeePayments;

  /// Save more tip: button that hides the tip for good.
  ///
  /// In en, this message translates to:
  /// **'Not for me'**
  String get saveNotForMe;

  /// Save more: over the blurred Premium tips, their count and combined monthly amount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more tip} other{{count} more tips}} · {amount} a month'**
  String saveLockedSummary(int count, String amount);

  /// Save more: loading message.
  ///
  /// In en, this message translates to:
  /// **'Working out your tips'**
  String get saveLoading;

  /// Save more: error title.
  ///
  /// In en, this message translates to:
  /// **'Could not work out your tips'**
  String get saveErrorTitle;

  /// Save more: error message.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong reading the data on this phone.'**
  String get saveErrorMessage;

  /// Save more, Free plan: shown when every open place was used with Not for me this month.
  ///
  /// In en, this message translates to:
  /// **'No free tips are left this month. They open again next month.'**
  String get saveNoFreeTips;

  /// Save more: shown when there are no tips.
  ///
  /// In en, this message translates to:
  /// **'Nothing to suggest yet'**
  String get saveEmptyTitle;

  /// Save more: why there are no tips.
  ///
  /// In en, this message translates to:
  /// **'Fincy looks for habits in four weeks of your payments. Tips show here once there is enough, and a tip you dismiss does not come back.'**
  String get saveEmptyMessage;

  /// Save more tip: food delivery headline.
  ///
  /// In en, this message translates to:
  /// **'Fewer food delivery orders'**
  String get saveTipFoodTitle;

  /// Save more tip: food delivery reason.
  ///
  /// In en, this message translates to:
  /// **'{count} orders in the last 4 weeks, {total} in all, about {each} each.'**
  String saveTipFoodWhy(int count, String total, String each);

  /// Save more tip: small payments headline.
  ///
  /// In en, this message translates to:
  /// **'Small payments add up'**
  String get saveTipSmallTitle;

  /// Save more tip: small payments reason.
  ///
  /// In en, this message translates to:
  /// **'{count} payments under ₹100 in the last 4 weeks, {total} in all.'**
  String saveTipSmallWhy(int count, String total);

  /// Save more tip: recurring payment headline; name is the payee.
  ///
  /// In en, this message translates to:
  /// **'Is {name} still worth it?'**
  String saveTipSubscriptionTitle(String name);

  /// Save more tip: recurring payment reason.
  ///
  /// In en, this message translates to:
  /// **'{amount} goes out each month, seen in {months, plural, =1{1 month} other{{months} months}}.'**
  String saveTipSubscriptionWhy(String amount, int months);

  /// Save more tip: weekend spend headline.
  ///
  /// In en, this message translates to:
  /// **'Weekends cost more than weekdays'**
  String get saveTipWeekendTitle;

  /// Save more tip: weekend spend reason.
  ///
  /// In en, this message translates to:
  /// **'About {weekend} a day on weekends against {weekday} a day on weekdays, over the last 4 weeks.'**
  String saveTipWeekendWhy(String weekend, String weekday);

  /// Save more tip: category above its average headline.
  ///
  /// In en, this message translates to:
  /// **'{category} is above your usual'**
  String saveTipCategoryTitle(String category);

  /// Save more tip: category above its average reason.
  ///
  /// In en, this message translates to:
  /// **'{count} payments, {total} in the last 4 weeks. Your usual is {average}.'**
  String saveTipCategoryWhy(int count, String total, String average);

  /// Save more tip: after-salary headline.
  ///
  /// In en, this message translates to:
  /// **'Your first week after salary is the heaviest'**
  String get saveTipSalaryTitle;

  /// Save more tip: after-salary reason.
  ///
  /// In en, this message translates to:
  /// **'Over your last {cycles, plural, =1{salary} other{{cycles} salaries}} the first week cost about {first} and a later week about {later}.'**
  String saveTipSalaryWhy(int cycles, String first, String later);

  /// Save more tip: cabs versus metro headline.
  ///
  /// In en, this message translates to:
  /// **'Cabs where the metro runs'**
  String get saveTipCabsTitle;

  /// Save more tip: cabs versus metro reason.
  ///
  /// In en, this message translates to:
  /// **'{cabCount} cab rides at about {cabFare} each, and {metroCount} metro trips at about {metroFare} each.'**
  String saveTipCabsWhy(
    int cabCount,
    String cabFare,
    int metroCount,
    String metroFare,
  );

  /// Save more tip: late-night orders headline.
  ///
  /// In en, this message translates to:
  /// **'Late-night orders'**
  String get saveTipLateTitle;

  /// Save more tip: late-night orders reason.
  ///
  /// In en, this message translates to:
  /// **'{count} orders after 11 pm in the last 4 weeks, {total} in all.'**
  String saveTipLateWhy(int count, String total);

  /// Day 1 to a day of a month, such as 1–8 Nov. {month} is the short month name.
  ///
  /// In en, this message translates to:
  /// **'{last, plural, =1{1 {month}} other{1–{last} {month}}}'**
  String insightsDayRange(int last, String month);

  /// Pace pill: spending so far is below the same days of last month. {range} is such as 1–8 Nov.
  ///
  /// In en, this message translates to:
  /// **'{amount} less than {range}'**
  String insightsPaceLess(String amount, String range);

  /// Pace pill: spending so far is above the same days of last month.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than {range}'**
  String insightsPaceMore(String amount, String range);

  /// Pace pill: spending so far equals the same days of last month.
  ///
  /// In en, this message translates to:
  /// **'Same as {range}'**
  String insightsPaceSame(String range);

  /// Pace pill: last month's same days have no spending to compare with.
  ///
  /// In en, this message translates to:
  /// **'Nothing spent in {range} to compare'**
  String insightsPaceNone(String range);

  /// Month-end forecast next to the pace pill.
  ///
  /// In en, this message translates to:
  /// **'On pace for {amount}'**
  String insightsPaceForecast(String amount);

  /// Label above the biggest payees of the month on Insights.
  ///
  /// In en, this message translates to:
  /// **'Top spends this month'**
  String get insightsTopSpendsTitle;

  /// Title when there is no spending this month to rank.
  ///
  /// In en, this message translates to:
  /// **'No spending yet'**
  String get insightsTopSpendsEmptyTitle;

  /// Reason shown with the empty top spends.
  ///
  /// In en, this message translates to:
  /// **'Payments you make this month will rank here.'**
  String get insightsTopSpendsEmptyMessage;

  /// Subtitle of a top spends row: category and number of payments.
  ///
  /// In en, this message translates to:
  /// **'{category} · {count, plural, =1{1 payment} other{{count} payments}}'**
  String insightsTopSpendMeta(String category, int count);

  /// Top spends row for payments with no payee name.
  ///
  /// In en, this message translates to:
  /// **'Unnamed payments'**
  String get insightsTopSpendUnnamed;

  /// Label of the Save more card on Insights.
  ///
  /// In en, this message translates to:
  /// **'Save more'**
  String get insightsSaveEyebrow;

  /// Save more card: what could be kept each month.
  ///
  /// In en, this message translates to:
  /// **'{amount} / month'**
  String insightsSaveAmount(String amount);

  /// Save more card: how many tips the amount comes from.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{you could keep, from 1 small change} other{you could keep, from {count} small changes}}'**
  String insightsSaveFrom(int count);

  /// Save more card title when no tip is open.
  ///
  /// In en, this message translates to:
  /// **'No savings tips yet'**
  String get insightsSaveEmptyTitle;

  /// Save more card reason when no tip is open.
  ///
  /// In en, this message translates to:
  /// **'No tips right now. Fincy looks at your last four weeks of payments.'**
  String get insightsSaveEmptyMessage;

  /// Spoken label of the savings ring.
  ///
  /// In en, this message translates to:
  /// **'Keeping {rate}% of last month\'s income, could reach {reach}%'**
  String insightsSaveRate(int rate, int reach);

  /// Under the percent in the savings ring when more was spent than received.
  ///
  /// In en, this message translates to:
  /// **'over'**
  String get insightsSaveOver;

  /// Spoken label of the savings ring without a target.
  ///
  /// In en, this message translates to:
  /// **'Keeping {rate}% of last month\'s income'**
  String insightsSaveRateOnly(int rate);

  /// Spoken label of the savings ring after an overspent month.
  ///
  /// In en, this message translates to:
  /// **'Spent {over}% more than last month\'s income'**
  String insightsSaveOverOnly(int over);

  /// Spoken label of the savings ring: overspent, still overspent with the tips.
  ///
  /// In en, this message translates to:
  /// **'Spent {over}% more than last month\'s income, could cut that to {reach}%'**
  String insightsSaveOverCut(int over, int reach);

  /// Spoken label of the savings ring: overspent, keeping money with the tips.
  ///
  /// In en, this message translates to:
  /// **'Spent {over}% more than last month\'s income, could keep {reach}%'**
  String insightsSaveOverKeep(int over, int reach);

  /// Title of the Compare tile on Insights.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get insightsCompareTile;

  /// Compare tile: the change in spending against last month. {change} is such as −13%.
  ///
  /// In en, this message translates to:
  /// **'Spending {change} vs same days of {month}'**
  String insightsCompareChange(String change, String month);

  /// Compare tile reason when last month's same days have no spending.
  ///
  /// In en, this message translates to:
  /// **'Nothing spent on the same days of {month} to compare'**
  String insightsCompareNone(String month);

  /// Title of the Your habits tile on Insights.
  ///
  /// In en, this message translates to:
  /// **'Your habits'**
  String get insightsHabitsTile;

  /// Your habits tile subtitle.
  ///
  /// In en, this message translates to:
  /// **'When you spend'**
  String get insightsHabitsSub;

  /// Your habits tile subtitle with patterns waiting for an answer.
  ///
  /// In en, this message translates to:
  /// **'When you spend · {count} to confirm'**
  String insightsHabitsSubConfirm(int count);

  /// Your habits tile reason when the heatmap has no spend.
  ///
  /// In en, this message translates to:
  /// **'No payments to chart yet'**
  String get insightsHabitsEmpty;

  /// Spoken label of the habits tile badge.
  ///
  /// In en, this message translates to:
  /// **'{count} to confirm'**
  String insightsHabitsBadge(int count);

  /// Your habits screen title.
  ///
  /// In en, this message translates to:
  /// **'Your habits'**
  String get habitsTitle;

  /// Your habits: loading.
  ///
  /// In en, this message translates to:
  /// **'Looking at your habits'**
  String get habitsLoading;

  /// Your habits: failed to load.
  ///
  /// In en, this message translates to:
  /// **'Could not load your habits'**
  String get habitsErrorTitle;

  /// Your habits: failed to load.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on this phone. Try again.'**
  String get habitsErrorMessage;

  /// Your habits: heatmap card heading.
  ///
  /// In en, this message translates to:
  /// **'When you spend'**
  String get habitsHeatTitle;

  /// Your habits: the heatmap covers this month and the two before.
  ///
  /// In en, this message translates to:
  /// **'last 3 months'**
  String get habitsHeatRange;

  /// Your habits: why the heatmap is empty.
  ///
  /// In en, this message translates to:
  /// **'No spending in the last 3 months yet.'**
  String get habitsHeatEmpty;

  /// Heatmap axis label: first band.
  ///
  /// In en, this message translates to:
  /// **'6 am'**
  String get habitsAxisMorning;

  /// Heatmap axis label.
  ///
  /// In en, this message translates to:
  /// **'Noon'**
  String get habitsAxisNoon;

  /// Heatmap axis label.
  ///
  /// In en, this message translates to:
  /// **'6 pm'**
  String get habitsAxisEvening;

  /// Heatmap axis label.
  ///
  /// In en, this message translates to:
  /// **'12 am'**
  String get habitsAxisMidnight;

  /// Screen reader label of the heatmap.
  ///
  /// In en, this message translates to:
  /// **'Spending by weekday and time of day. Peak: {when}.'**
  String habitsHeatSemantics(String when);

  /// Your habits: the busiest weekday and hours, and the category that took most of it.
  ///
  /// In en, this message translates to:
  /// **'Peak: {when} · mostly {category}'**
  String habitsPeak(String when, String category);

  /// A weekday and an hour range, e.g. Friday 8-10pm.
  ///
  /// In en, this message translates to:
  /// **'{day} {hours}'**
  String habitsPeakWhen(String day, String hours);

  /// Your habits: after-salary card heading.
  ///
  /// In en, this message translates to:
  /// **'After salary day'**
  String get habitsSalaryTitle;

  /// Your habits: caption under the first-week percentage. It is the latest salary cycle; date is when that salary came in.
  ///
  /// In en, this message translates to:
  /// **'of what you spent in the 4 weeks after your {date} salary went in the first week'**
  String habitsSalaryShare(String date);

  /// Your habits: no salary found.
  ///
  /// In en, this message translates to:
  /// **'Fincy hasn\'t spotted a regular salary yet.'**
  String get habitsSalaryEmpty;

  /// Screen reader label of the after-salary card.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent in the first week. {weeks}'**
  String habitsSalarySemantics(int percent, String weeks);

  /// Short name of week n after salary.
  ///
  /// In en, this message translates to:
  /// **'W{n}'**
  String habitsWeekLabel(int n);

  /// Screen reader text for one week after salary.
  ///
  /// In en, this message translates to:
  /// **'Week {n} {amount}'**
  String habitsWeekSemantics(int n, String amount);

  /// Your habits: how many patterns wait for an answer.
  ///
  /// In en, this message translates to:
  /// **'{count} to confirm'**
  String habitsPatternsConfirm(int count);

  /// Your habits: link to every pattern.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get habitsPatternsViewAll;

  /// Your habits: no pattern waits for an answer.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your OK right now.'**
  String get habitsPatternsNone;

  /// Habit card sentence under the share of spend on the busiest weekday, e.g. of your spending lands on Fridays.
  ///
  /// In en, this message translates to:
  /// **'of your spending lands on {weekday}s'**
  String habitFactsBiggestDay(String weekday);

  /// Habit card sentence under the typical (median) payment amount.
  ///
  /// In en, this message translates to:
  /// **'your typical payment'**
  String get habitFactsMedian;

  /// Habit card sentence under the share of spend that goes to people.
  ///
  /// In en, this message translates to:
  /// **'goes to people, not shops'**
  String get habitFactsPeople;

  /// Row word of a received payment nobody sorted: Fincy's unconfirmed guess at its category, shown muted.
  ///
  /// In en, this message translates to:
  /// **'{category}?'**
  String txnTypeIncomeGuess(String category);

  /// Pill on the transaction page of a received payment nobody sorted: Fincy's unconfirmed guess at its category.
  ///
  /// In en, this message translates to:
  /// **'Looks like {category}'**
  String txnLooksLike(String category);

  /// Small button next to the Looks like pill: confirms the guessed income category.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get txnGuessYes;

  /// Spoken label of the small check button on a row that confirms the guessed income category.
  ///
  /// In en, this message translates to:
  /// **'Confirm {category}'**
  String txnConfirmCategory(String category);

  /// Type label of a payment Fincy could not place.
  ///
  /// In en, this message translates to:
  /// **'Check this'**
  String get txnTypeCheck;

  /// Type label of a spend sorted by one of the user's patterns.
  ///
  /// In en, this message translates to:
  /// **'{category} · your pattern'**
  String txnTypeSpendPattern(String category);

  /// Type label of a spend the user typed in.
  ///
  /// In en, this message translates to:
  /// **'{category} · Added by you'**
  String txnTypeSpendManual(String category);

  /// Time or date after the type label on a transaction row.
  ///
  /// In en, this message translates to:
  /// **'· {when}'**
  String txnRowWhen(String when);

  /// Spoken label of a transaction row, before its amount.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {type}, {when}'**
  String txnRowSemantics(String payee, String type, String when);

  /// Spoken label of a received payment's row that has an income category, before its amount: the direction first, then the category.
  ///
  /// In en, this message translates to:
  /// **'{payee}, received, {type}, {when}'**
  String txnRowSemanticsReceived(String payee, String type, String when);

  /// Detail: why the income category of a received payment, learned from the user's own sorting of the same payer or of payers with the same word in their name.
  ///
  /// In en, this message translates to:
  /// **'Like earlier payments you sorted as {category}'**
  String txnWhyLearnedIncome(String category);

  /// Category sheet for a received payment: the search matches none of its income categories.
  ///
  /// In en, this message translates to:
  /// **'No category matches \"{query}\"'**
  String categoryChoicesNoMatch(String query);

  /// Title of the full-screen month calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendarTitle;

  /// Month and year heading of the calendar, for example December 2026.
  ///
  /// In en, this message translates to:
  /// **'{month} {year}'**
  String calendarMonthTitle(String month, String year);

  /// Screen reader label of the Home month card: the month, what was spent and what a tap does.
  ///
  /// In en, this message translates to:
  /// **'{month}, {amount} spent. Opens the calendar'**
  String calendarCardLabel(String month, String amount);

  /// Screen reader label of the Home month card while amounts are hidden.
  ///
  /// In en, this message translates to:
  /// **'{month}. Opens the calendar'**
  String calendarCardLabelMasked(String month);

  /// Date span of a week row on the Home month card, such as 7–13 (en dash).
  ///
  /// In en, this message translates to:
  /// **'{start}–{end}'**
  String calendarWeekSpan(String start, String end);

  /// Short date of the busiest day, such as Fri 4 Dec.
  ///
  /// In en, this message translates to:
  /// **'{weekday} {day} {month}'**
  String calendarBusiestDate(String weekday, String day, String month);

  /// Pill under the Home month card grid: the day with the most spending and what was spent.
  ///
  /// In en, this message translates to:
  /// **'Busiest day: {date} · {amount}'**
  String calendarBusiestDay(String date, String amount);

  /// Busiest-day pill while amounts are hidden.
  ///
  /// In en, this message translates to:
  /// **'Busiest day: {date}'**
  String calendarBusiestDayMasked(String date);

  /// Screen reader label of the Home month card: the month, what was spent, the busiest day and its amount, and what a tap does.
  ///
  /// In en, this message translates to:
  /// **'{month}, {amount} spent. Busiest day {date}, {peak}. Opens the calendar'**
  String calendarCardLabelBusiest(
    String month,
    String amount,
    String date,
    String peak,
  );

  /// Tooltip of the button that shows the previous month.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get calendarPrevMonth;

  /// Tooltip of the button that shows the next month.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get calendarNextMonth;

  /// Shown under the calendar when the chosen day has no transactions.
  ///
  /// In en, this message translates to:
  /// **'No spending'**
  String get calendarNoSpending;

  /// Calendar day list for a day after today.
  ///
  /// In en, this message translates to:
  /// **'This day is still to come'**
  String get calendarDayFuture;

  /// Heading above the chosen day's transactions, for example Tuesday, 8 December.
  ///
  /// In en, this message translates to:
  /// **'{weekday}, {day} {month}'**
  String calendarDayTitle(String weekday, String day, String month);

  /// Screen reader label of a calendar day with spending.
  ///
  /// In en, this message translates to:
  /// **'{date}, {amount} spent'**
  String calendarDaySpent(String date, String amount);

  /// Screen reader label of a calendar day with no spending.
  ///
  /// In en, this message translates to:
  /// **'{date}, no spending'**
  String calendarDayNone(String date);

  /// Screen reader label of a calendar day while amounts are hidden.
  ///
  /// In en, this message translates to:
  /// **'{date}'**
  String calendarDayHidden(String date);

  /// Title of the notification-access disclosure screen shown before the system Notification access screen.
  ///
  /// In en, this message translates to:
  /// **'Read payment notifications'**
  String get notifAccessTitle;

  /// Which apps' notifications are read, as in NotificationAllowlist.kt; used in the onboarding disclosure and in Settings so both say the same.
  ///
  /// In en, this message translates to:
  /// **'payment, bank and shopping apps such as Google Pay, PhonePe, Paytm and Amazon'**
  String get notifAccessApps;

  /// Notification-access disclosure: what is read.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads notifications from {apps}, to catch payments with no SMS.'**
  String notifAccessReads(String apps);

  /// Notification-access disclosure: what is ignored.
  ///
  /// In en, this message translates to:
  /// **'It ignores all other apps, your chats and one-time passwords (OTPs). It does not read SMS this way.'**
  String get notifAccessIgnores;

  /// Notification-access disclosure: where the text stays and how to stop.
  ///
  /// In en, this message translates to:
  /// **'The text of notifications never leaves your phone. You can switch this off any time in Android settings.'**
  String get notifAccessStays;

  /// Notification-access disclosure: Gmail's notification only wakes a check of the linked mailbox; the notification text is never read. Shown wherever the disclosure is shown.
  ///
  /// In en, this message translates to:
  /// **'When the Gmail app shows a new email, Fincy checks your linked Gmail for bank emails. It does not read the Gmail notification itself.'**
  String get notifAccessGmail;

  /// Notification-access disclosure: the button that opens Android Notification access.
  ///
  /// In en, this message translates to:
  /// **'Allow notification access'**
  String get notifAccessAllow;

  /// Notification-access disclosure: the button that skips the step.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notifAccessNotNow;

  /// Notification-access disclosure: what happens after the button.
  ///
  /// In en, this message translates to:
  /// **'Android opens a settings screen. Switch Fincy on there, then come back.'**
  String get notifAccessOpenNote;

  /// Settings row: notification access is on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingsPaymentNotificationsOn;

  /// Settings row: notification access is off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsPaymentNotificationsOff;

  /// Settings screen: status row when access is on.
  ///
  /// In en, this message translates to:
  /// **'Notification access is on'**
  String get settingsPaymentNotificationsStatusOn;

  /// Settings screen: status row when access is off.
  ///
  /// In en, this message translates to:
  /// **'Notification access is off'**
  String get settingsPaymentNotificationsStatusOff;

  /// Settings screen: button that opens Android Notification access.
  ///
  /// In en, this message translates to:
  /// **'Open Android settings'**
  String get settingsPaymentNotificationsOpen;

  /// Title of the Gmail disclosure screen shown before Google asks for consent.
  ///
  /// In en, this message translates to:
  /// **'Read bank emails on this phone'**
  String get emailTitle;

  /// Gmail disclosure: what is read.
  ///
  /// In en, this message translates to:
  /// **'Only bank and card alert emails, found by the sender address. Your other mail is never opened.'**
  String get emailReads;

  /// Gmail disclosure: processing and storage.
  ///
  /// In en, this message translates to:
  /// **'Everything is processed on this phone. Only transaction details are kept; the email text never leaves it.'**
  String get emailStays;

  /// Gmail disclosure: unlinking, and what Google asks next.
  ///
  /// In en, this message translates to:
  /// **'You can unlink Gmail any time in Settings. Google will ask for read-only access to your mail next.'**
  String get emailUnlinkNote;

  /// Button that starts the Google consent for Gmail.
  ///
  /// In en, this message translates to:
  /// **'Link Gmail'**
  String get emailLink;

  /// Button that skips the Gmail step.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get emailNotNow;

  /// Gmail step: the user closed the Google screen.
  ///
  /// In en, this message translates to:
  /// **'Gmail was not linked. You can try again, or continue without it.'**
  String get emailCancelled;

  /// Gmail step: linking failed.
  ///
  /// In en, this message translates to:
  /// **'Could not link Gmail. Try again.'**
  String get emailFailed;

  /// Settings row and page title for the Gmail link.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsEmail;

  /// Settings Email row: a Gmail account is linked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get settingsEmailLinked;

  /// Settings Email row: no Gmail account is linked.
  ///
  /// In en, this message translates to:
  /// **'Not linked'**
  String get settingsEmailNotLinked;

  /// Settings Email page while the link state is being read.
  ///
  /// In en, this message translates to:
  /// **'Checking your Gmail link'**
  String get emailLoading;

  /// Settings: the linked Gmail address.
  ///
  /// In en, this message translates to:
  /// **'Linked: {email}'**
  String emailLinkedAs(String email);

  /// Settings: when the last Gmail run finished.
  ///
  /// In en, this message translates to:
  /// **'Last synced {when}'**
  String emailLastSync(String when);

  /// Settings: no Gmail run has finished.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get emailNeverSynced;

  /// Settings: a Gmail run is going.
  ///
  /// In en, this message translates to:
  /// **'Reading bank emails: {count} so far'**
  String emailSyncing(int count);

  /// Settings: button that reads new bank emails.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get emailSyncNow;

  /// Settings: button shown when Google no longer honours the consent.
  ///
  /// In en, this message translates to:
  /// **'Reconnect Gmail'**
  String get emailReconnect;

  /// Settings: explains the reconnect state.
  ///
  /// In en, this message translates to:
  /// **'Gmail access has ended, so new bank emails are not being read. Reconnect to carry on. Nothing you have is lost.'**
  String get emailReconnectNote;

  /// Settings: the last Gmail run could not connect.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Gmail. Fincy tries again the next time you open it.'**
  String get emailOfflineNote;

  /// Settings: Gmail refuses the app for a reason reconnecting does not fix.
  ///
  /// In en, this message translates to:
  /// **'Gmail can\'t be reached right now. Fincy tries again the next time you open it.'**
  String get emailUnreachableNote;

  /// Settings: shown after unlink when Google's revoke was not confirmed.
  ///
  /// In en, this message translates to:
  /// **'Gmail is unlinked on this phone, but Google could not confirm it. Also remove Fincy at myaccount.google.com/permissions.'**
  String get emailUnlinkUnconfirmed;

  /// Settings: heading of the list of sender addresses that are read.
  ///
  /// In en, this message translates to:
  /// **'Bank senders'**
  String get emailSendersTitle;

  /// Settings: explains the sender list.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads mail from these senders and the banks it already knows. Add one if your bank is missing.'**
  String get emailSendersNote;

  /// Settings: label of the field for a new sender address.
  ///
  /// In en, this message translates to:
  /// **'Add a sender'**
  String get emailSenderAdd;

  /// Settings: button that adds the typed sender.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get emailSenderAddAction;

  /// Settings: the typed sender is not an email address.
  ///
  /// In en, this message translates to:
  /// **'Enter an address like alerts@yourbank.com'**
  String get emailSenderInvalid;

  /// Settings: label of the button that removes a sender.
  ///
  /// In en, this message translates to:
  /// **'Remove {address}'**
  String emailSenderRemove(String address);

  /// Settings: the user has added no senders.
  ///
  /// In en, this message translates to:
  /// **'No senders added.'**
  String get emailSenderNone;

  /// Settings: button that unlinks Gmail.
  ///
  /// In en, this message translates to:
  /// **'Unlink Gmail'**
  String get emailUnlink;

  /// Settings: title of the unlink confirmation.
  ///
  /// In en, this message translates to:
  /// **'Unlink Gmail?'**
  String get emailUnlinkTitle;

  /// Settings: unlink confirmation text.
  ///
  /// In en, this message translates to:
  /// **'Fincy stops reading your mail and Google is told to end its access. Transactions already found stay unless you choose to remove them.'**
  String get emailUnlinkMessage;

  /// Settings: option to delete email-only transactions on unlink.
  ///
  /// In en, this message translates to:
  /// **'Also remove transactions found only in email'**
  String get emailUnlinkRemove;

  /// Settings: confirm button of the unlink sheet.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get emailUnlinkConfirm;

  /// Pattern card: the category its payments get.
  ///
  /// In en, this message translates to:
  /// **'Goes to {category}'**
  String patternGoesTo(String category);

  /// Type label of a clubbed group of linked payments on a transaction row.
  ///
  /// In en, this message translates to:
  /// **'Linked · {count} payments'**
  String txnTypeLinked(int count);

  /// Type label of a linked payment when its group size is not known.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get txnTypeLinkedPlain;

  /// Printed before the zero amount of a linked group that nets to nothing; the amount follows, so it reads Settled · ₹0.
  ///
  /// In en, this message translates to:
  /// **'Settled · '**
  String get linkedSettledPrefix;

  /// Small chip on a payment Fincy thinks belongs to a group of linked payments.
  ///
  /// In en, this message translates to:
  /// **'Linked?'**
  String get linkedChip;

  /// Button that counts every payment of a suggested group on its own.
  ///
  /// In en, this message translates to:
  /// **'Keep separate'**
  String get linkedKeepSeparate;

  /// Small line under Club while swiping a suggested group right: how many ticked payments it clubs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} payment} other{{count} payments}}'**
  String linkedReviewPayments(int count);

  /// Small line under Keep separate while swiping a suggested group left.
  ///
  /// In en, this message translates to:
  /// **'Count on their own'**
  String get linkedKeepSeparateSub;

  /// Button that undoes a club so each payment counts on its own again.
  ///
  /// In en, this message translates to:
  /// **'Unclub'**
  String get linkedUnclub;

  /// Screen reader label of a deck card; net is spoken text such as 'Net ₹100 paid'.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {count} payments that look like one, net {net}. Opens the group.'**
  String linkedDeckSemantics(String payee, int count, String net);

  /// Screen reader label of a deck card while amounts are hidden: no net is spoken.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {count} payments that look like one, amount hidden. Opens the group.'**
  String linkedDeckSemanticsMasked(String payee, int count);

  /// Small line on a small deck card in the Home row: the dates and how many payments.
  ///
  /// In en, this message translates to:
  /// **'{range} · {count}'**
  String linkedMiniEyebrow(String range, int count);

  /// Small caption under the net amount on a small deck card.
  ///
  /// In en, this message translates to:
  /// **'net'**
  String get linkedNetCaption;

  /// Heading over the row of linked-payment suggestions on Home and Insights.
  ///
  /// In en, this message translates to:
  /// **'Linked payments?'**
  String get linkedSectionTitle;

  /// Link beside the Linked payments? heading that opens the list of every suggestion.
  ///
  /// In en, this message translates to:
  /// **'See all {count}'**
  String linkedSeeAll(int count);

  /// Link under the suggestion card to the rest of the suggestions.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String linkedMore(int count);

  /// Spoken label of the suggestion card.
  ///
  /// In en, this message translates to:
  /// **'{payee}, {count} payments that look like one'**
  String linkedCardSemantics(String payee, int count);

  /// Title of the screen for one group of linked payments and of the list of suggestions.
  ///
  /// In en, this message translates to:
  /// **'Linked payments'**
  String get linkedGroupTitle;

  /// Note on the group screen while the group is only a suggestion.
  ///
  /// In en, this message translates to:
  /// **'Counted on their own until you decide.'**
  String get linkedSuggestedNote;

  /// Note on the group screen once the payments are clubbed.
  ///
  /// In en, this message translates to:
  /// **'Counted once, as the net.'**
  String get linkedClubbedNote;

  /// Note on a group the user kept separate or unclubbed.
  ///
  /// In en, this message translates to:
  /// **'Kept separate. Each payment counts on its own.'**
  String get linkedSeparateNote;

  /// Message on the list of suggestions when every one has been answered.
  ///
  /// In en, this message translates to:
  /// **'Nothing to decide right now.'**
  String get linkedNoSuggestions;

  /// Title of the screen for a group that no longer exists.
  ///
  /// In en, this message translates to:
  /// **'Group not found'**
  String get linkedNotFoundTitle;

  /// Message of the screen for a group that no longer exists.
  ///
  /// In en, this message translates to:
  /// **'This group of payments is gone.'**
  String get linkedNotFoundMessage;

  /// Small capital tag on a suggested group of linked payments: how many payments and over how many days. Shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Linked? · {count} payments · {days, plural, =1{1 day} other{{days} days}}'**
  String linkedTagSuggested(int count, int days);

  /// Small capital tag on a clubbed group of linked payments: how many payments and over how many days. Shown in capitals.
  ///
  /// In en, this message translates to:
  /// **'Linked · {count} payments · {days, plural, =1{1 day} other{{days} days}}'**
  String linkedTagClubbed(int count, int days);

  /// Net readout of linked payments when more came in than went out.
  ///
  /// In en, this message translates to:
  /// **'Net {amount} received'**
  String linkedNetReceived(String amount);

  /// Net readout of linked payments when more went out than came in.
  ///
  /// In en, this message translates to:
  /// **'Net {amount} paid'**
  String linkedNetPaid(String amount);

  /// Net readout of linked payments that cancel out; the amount is zero.
  ///
  /// In en, this message translates to:
  /// **'Settled {amount}'**
  String linkedNetSettled(String amount);

  /// Button that clubs the chosen payments of a suggested group; the number is how many are chosen.
  ///
  /// In en, this message translates to:
  /// **'Club {count}'**
  String linkedClubCount(int count);

  /// Hint on the suggestion card when fewer than two payments are ticked.
  ///
  /// In en, this message translates to:
  /// **'Keep at least 2 payments ticked to club them.'**
  String get linkedPickTwo;

  /// Button on a clubbed group that adds a nearby payment with the same person.
  ///
  /// In en, this message translates to:
  /// **'Add payment'**
  String get linkedAddPayment;

  /// Title of the sheet that lists nearby payments with the same person.
  ///
  /// In en, this message translates to:
  /// **'Add a payment'**
  String get linkedAddTitle;

  /// Message in the add-payment sheet when there is nothing to add.
  ///
  /// In en, this message translates to:
  /// **'No other payment with this person within 7 days.'**
  String get linkedAddNone;

  /// Spoken label of the button that takes one payment out of a clubbed group.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get linkedRemovePayment;

  /// Spoken label of the part of a payment row that opens the payment, such as Open payment Aditya Sharma, Fri 4 Dec.
  ///
  /// In en, this message translates to:
  /// **'Open payment {label}'**
  String openPaymentSemantics(String label);

  /// Spoken label of the checkbox of a payment in a suggested group.
  ///
  /// In en, this message translates to:
  /// **'Include this payment'**
  String get linkedTickSemantics;

  /// Spoken label of a payment in the add-payment sheet.
  ///
  /// In en, this message translates to:
  /// **'Add this payment to the group'**
  String get linkedAddSemantics;

  /// Title of the card that suggests clubbing payments with one person.
  ///
  /// In en, this message translates to:
  /// **'These look like one payment'**
  String get linkedCardTitle;

  /// Label before the net amount of a group of linked payments.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get linkedNet;

  /// Heading above the payments of a linked group.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get linkedPaymentsHeader;

  /// Under the net on the group page: more came in than went out, how many payments are ticked and their date range.
  ///
  /// In en, this message translates to:
  /// **'net received · {count, plural, =1{1 payment} other{{count} payments}} · {range}'**
  String linkedCaptionReceived(int count, String range);

  /// Under the net on the group page: more went out than came in, how many payments are ticked and their date range.
  ///
  /// In en, this message translates to:
  /// **'net paid · {count, plural, =1{1 payment} other{{count} payments}} · {range}'**
  String linkedCaptionPaid(int count, String range);

  /// Under the net on the group page: the ticked payments cancel out, how many and their date range.
  ///
  /// In en, this message translates to:
  /// **'settled · {count, plural, =1{1 payment} other{{count} payments}} · {range}'**
  String linkedCaptionSettled(int count, String range);

  /// Caption under a suggested group when no payment is ticked.
  ///
  /// In en, this message translates to:
  /// **'No payments ticked'**
  String get linkedCaptionNone;

  /// Group page: label over the total that came in.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get linkedTotalReceived;

  /// Group page: label over the total that went out.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get linkedTotalPaid;

  /// Group page: label over the list of payments.
  ///
  /// In en, this message translates to:
  /// **'Payments in this group'**
  String get linkedPaymentsIn;

  /// Group page: ticks every payment.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get linkedSelectAll;

  /// Group page: unticks every payment.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get linkedDeselectAll;

  /// Group page: a payment that came in from this person.
  ///
  /// In en, this message translates to:
  /// **'Received from {name}'**
  String linkedReceivedFrom(String name);

  /// Group page: a payment that went out to this person.
  ///
  /// In en, this message translates to:
  /// **'Paid to {name}'**
  String linkedPaidTo(String name);

  /// Group page: the day, date and time of a payment, such as Fri 4 Dec · 1:00 pm.
  ///
  /// In en, this message translates to:
  /// **'{date} · {time}'**
  String linkedPaymentWhen(String date, String time);

  /// Small tag: the payment was a UPI payment.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get linkedSourceUpi;

  /// Small tag: the payment came from a bank text message.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get linkedSourceSms;

  /// Small tag: the payment came from a bank statement.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get linkedSourceStatement;

  /// Small tag: the payment came from an email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get linkedSourceEmail;

  /// Small tag: the payment came from a notification.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get linkedSourceNotification;

  /// Small tag: the user added the payment by hand.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get linkedSourceManual;

  /// Group page button that clubs the ticked payments.
  ///
  /// In en, this message translates to:
  /// **'Club {count, plural, =1{1 payment} other{{count} payments}}'**
  String linkedClubPayments(int count);

  /// Group page button text while fewer than two payments are ticked.
  ///
  /// In en, this message translates to:
  /// **'Pick 2 or more'**
  String get linkedPickTwoMore;

  /// Hint of the search field in the category sheet.
  ///
  /// In en, this message translates to:
  /// **'Search or create a category'**
  String get categorySearchHint;

  /// Row that makes a category named after the search text.
  ///
  /// In en, this message translates to:
  /// **'Create “{name}”'**
  String categoryCreateFromSearch(String name);

  /// Marks the category Fincy guessed in the category sheet.
  ///
  /// In en, this message translates to:
  /// **'Fincy\'s guess'**
  String get categoryFincysGuess;

  /// Category sheet: the payment being sorted.
  ///
  /// In en, this message translates to:
  /// **'For {payee} · {amount} · {date}'**
  String categorySheetFor(String payee, String amount, String date);

  /// Small label above the row of the user's own categories in a category picker.
  ///
  /// In en, this message translates to:
  /// **'Your categories'**
  String get categoryYours;

  /// Row that opens the new-category sheet.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get categoryNew;

  /// Settings: header of the categories the user made.
  ///
  /// In en, this message translates to:
  /// **'Your categories'**
  String get categoryYoursTitle;

  /// Settings: no user categories yet.
  ///
  /// In en, this message translates to:
  /// **'None yet. Make one for something you spend on that is not listed.'**
  String get categoryYoursEmpty;

  /// Settings: header of the built-in categories.
  ///
  /// In en, this message translates to:
  /// **'Built in'**
  String get categoryBuiltInTitle;

  /// Title of the sheet that makes a category.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get categoryEditorNewTitle;

  /// Title of the sheet that changes a category.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get categoryEditorEditTitle;

  /// Label of the category name field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get categoryNameLabel;

  /// Counter under the category name field.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String categoryNameCounter(int count, int max);

  /// Header of the icon choices.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get categoryIconTitle;

  /// Header of the colour choices.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get categoryColourTitle;

  /// Spoken label of one icon choice.
  ///
  /// In en, this message translates to:
  /// **'Icon {n}'**
  String categoryIconOption(int n);

  /// Spoken label of one colour choice.
  ///
  /// In en, this message translates to:
  /// **'Colour {n}'**
  String categoryColourOption(int n);

  /// Button that saves a category.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get categorySave;

  /// Shown when the category name is empty.
  ///
  /// In en, this message translates to:
  /// **'Give it a name.'**
  String get categoryErrorEmpty;

  /// Shown when the category name is too long.
  ///
  /// In en, this message translates to:
  /// **'Use 24 characters or fewer.'**
  String get categoryErrorTooLong;

  /// Shown when the category name is taken.
  ///
  /// In en, this message translates to:
  /// **'You already have a category with that name.'**
  String get categoryErrorDuplicate;

  /// Tooltip of the edit button of a category.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String categoryEditTooltip(String name);

  /// Title of the delete-category sheet.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String categoryDeleteTitle(String name);

  /// Message of the delete-category sheet.
  ///
  /// In en, this message translates to:
  /// **'Its payments, rules and budget move to the category you pick.'**
  String get categoryDeleteMessage;

  /// Header of the choice of where deleted category payments go.
  ///
  /// In en, this message translates to:
  /// **'Move them to'**
  String get categoryMoveToTitle;

  /// Button that deletes a category.
  ///
  /// In en, this message translates to:
  /// **'Delete category'**
  String get categoryDeleteAction;

  /// Tooltip of the delete button of a category.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String categoryDeleteTooltip(String name);

  /// Title of the swipe review screen for linked-payment suggestions.
  ///
  /// In en, this message translates to:
  /// **'Review linked payments'**
  String get linkedReviewTitle;

  /// Small button beside See all that opens the swipe review of linked-payment suggestions.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get linkedReviewButton;

  /// Spoken label of the Review button.
  ///
  /// In en, this message translates to:
  /// **'Review linked payments one by one'**
  String get linkedReviewButtonSemantics;

  /// Review screen: which suggestion is on top.
  ///
  /// In en, this message translates to:
  /// **'{current} of {total}'**
  String linkedReviewCounter(int current, int total);

  /// Review screen: shown when every suggestion has an answer.
  ///
  /// In en, this message translates to:
  /// **'All linked payments reviewed'**
  String get linkedReviewDoneTitle;

  /// Review screen: what the user decided, shown when done.
  ///
  /// In en, this message translates to:
  /// **'{clubbed} clubbed · {kept} kept separate'**
  String linkedReviewDoneCounts(int clubbed, int kept);

  /// Review screen: button that goes back when every suggestion is answered.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get linkedReviewDone;

  /// Home section and Full view: title of the payments Fincy asks about.
  ///
  /// In en, this message translates to:
  /// **'Just paid'**
  String get justPaidTitle;

  /// Just paid: how many cards are left. One card can hold several payments of one payee, so it never says payments.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 card left} other{{n} cards left}}'**
  String justPaidLeft(int n);

  /// Just paid: text action that opens the full-screen page.
  ///
  /// In en, this message translates to:
  /// **'Full view'**
  String get justPaidFullView;

  /// Just paid card: small tag above the guessed category; reason says why.
  ///
  /// In en, this message translates to:
  /// **'Fincy\'s guess · {reason}'**
  String justPaidGuessTag(String reason);

  /// Just paid card: tag when Fincy has no guess.
  ///
  /// In en, this message translates to:
  /// **'No guess yet'**
  String get justPaidNoGuess;

  /// Just paid card: question when there is no guess.
  ///
  /// In en, this message translates to:
  /// **'What was it?'**
  String get justPaidWhatWasIt;

  /// Just paid card: the guessed category as a question.
  ///
  /// In en, this message translates to:
  /// **'{category}?'**
  String justPaidCategoryQuestion(String category);

  /// Just paid card: accepts the guess.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get justPaidYes;

  /// Just paid card: flips the card to pick another category.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get justPaidChange;

  /// Just paid card, Full view: opens a split of this payment with friends.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get justPaidSplit;

  /// Just paid card, Home: screen-reader label of the icon-only split pill.
  ///
  /// In en, this message translates to:
  /// **'Split this'**
  String get justPaidSplitThis;

  /// Just paid card: flips the card when there is no guess.
  ///
  /// In en, this message translates to:
  /// **'Pick a category'**
  String get justPaidPick;

  /// Just paid card: shown when a right swipe is blocked because there is no guess.
  ///
  /// In en, this message translates to:
  /// **'Pick a category first'**
  String get justPaidPickFirst;

  /// Just paid card: left swipe label that moves the card to the back.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get justPaidLater;

  /// Just paid card: second line of the left swipe preview.
  ///
  /// In en, this message translates to:
  /// **'Back of the stack'**
  String get justPaidBackOfStack;

  /// Just paid card: right swipe preview for an always answer.
  ///
  /// In en, this message translates to:
  /// **'Every {payee} payment'**
  String justPaidEveryPayee(String payee);

  /// Just paid card back: switch that makes the answer a rule.
  ///
  /// In en, this message translates to:
  /// **'Use for every {payee} payment'**
  String justPaidUseForEvery(String payee);

  /// Just paid card back, under the title: the amount, then when it was paid (for example '₹486.00 · Today, 1:12 pm').
  ///
  /// In en, this message translates to:
  /// **'{amount} · {when}'**
  String justPaidBackSubtitle(String amount, String when);

  /// Just paid card back: title.
  ///
  /// In en, this message translates to:
  /// **'What was {payee}?'**
  String justPaidWhatWas(String payee);

  /// Just paid card back: pill that opens the full category sheet.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get justPaidMore;

  /// Why Fincy guessed: a word in the payee name.
  ///
  /// In en, this message translates to:
  /// **'Name has “{word}”'**
  String justPaidWhyWord(String word);

  /// Why Fincy guessed: the payee looks like a person.
  ///
  /// In en, this message translates to:
  /// **'Looks like a person'**
  String get justPaidWhyPerson;

  /// Snackbar after answering with a rule.
  ///
  /// In en, this message translates to:
  /// **'{payee} is {category}. Every {payee} payment from now on.'**
  String justPaidAnsweredAlways(String payee, String category);

  /// Snackbar after answering for one payment.
  ///
  /// In en, this message translates to:
  /// **'This {payee} payment is {category}.'**
  String justPaidAnsweredOnce(String payee, String category);

  /// Snackbar action that takes back the answer.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get justPaidUndo;

  /// Just paid: hint under the card deck.
  ///
  /// In en, this message translates to:
  /// **'Swipe right for yes, left for later'**
  String get justPaidSwipeHint;

  /// Full view: title when every card is answered.
  ///
  /// In en, this message translates to:
  /// **'All caught up'**
  String get justPaidAllCaughtUp;

  /// Full view: summary when every card is answered and at least one answer was for one payment only.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{Nothing left to sort.} =1{1 payment sorted.} other{{n} payments sorted.}}'**
  String justPaidAllCaughtUpBody(int n);

  /// Full view: summary when every answer made a rule for its payee.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 payment sorted. Fincy will sort new payments to these payees the same way.} other{{n} payments sorted. Fincy will sort new payments to these payees the same way.}}'**
  String justPaidAllCaughtUpRules(int n);

  /// Full view: button that leaves the finished page.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get justPaidBackHome;

  /// Screen-reader label of the Full view close button.
  ///
  /// In en, this message translates to:
  /// **'Close Just paid'**
  String get justPaidCloseLabel;

  /// Screen-reader label of the Full view progress line.
  ///
  /// In en, this message translates to:
  /// **'{answered} of {total} sorted'**
  String justPaidProgressLabel(int answered, int total);

  /// Screen-reader action on a card: accepts the guess.
  ///
  /// In en, this message translates to:
  /// **'Yes, use Fincy\'s guess'**
  String get justPaidActionYes;

  /// Screen-reader action on a card: snoozes it.
  ///
  /// In en, this message translates to:
  /// **'Later, move to the back of the stack'**
  String get justPaidActionLater;

  /// Screen-reader hint on a Just paid card: tapping it opens that question in Full view.
  ///
  /// In en, this message translates to:
  /// **'Opens in Full view'**
  String get justPaidOpenHint;

  /// Screen-reader action on a card: flips it to pick a category.
  ///
  /// In en, this message translates to:
  /// **'Change the category'**
  String get justPaidActionChange;

  /// Just paid card, second line under the payee: bank, payment method and the time (today) or date.
  ///
  /// In en, this message translates to:
  /// **'{bank} · {method} · {when}'**
  String justPaidSubLine(String bank, String method, String when);

  /// Like justPaidSubLine for a payment added by hand, which has no bank.
  ///
  /// In en, this message translates to:
  /// **'{method} · {when}'**
  String justPaidSubLineNoBank(String method, String when);

  /// Just paid card, second line when the payee has several payments to sort.
  ///
  /// In en, this message translates to:
  /// **'{bank} · {method} · {when} · {count} payments'**
  String justPaidSubLineMany(
    String bank,
    String method,
    String when,
    int count,
  );

  /// Like justPaidSubLineMany for payments added by hand, which have no bank.
  ///
  /// In en, this message translates to:
  /// **'{method} · {when} · {count, plural, =1{1 payment} other{{count} payments}}'**
  String justPaidSubLineNoBankMany(String method, String when, int count);

  /// Just paid card: the day word for a payment made yesterday, before the time.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get justPaidYesterday;

  /// Payment alerts: the name of the notification channel the system settings list.
  ///
  /// In en, this message translates to:
  /// **'Payment alerts'**
  String get alertChannelName;

  /// Payment alerts: the group summary notification title. The amount is the day's total, or the hidden-amount mask.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment today · {amount}} other{{count} payments today · {amount}}}'**
  String alertSummaryTitle(int count, String amount);

  /// Payment alerts (Android 14+): the hint line under a notification that has a suggested category; swiping it away applies the suggestion.
  ///
  /// In en, this message translates to:
  /// **'Swipe to accept'**
  String get alertSwipeAccept;

  /// Payment alerts (Android 14+): the hint line under a notification that has no suggested category; swiping it away just dismisses it.
  ///
  /// In en, this message translates to:
  /// **'Swipe to dismiss'**
  String get alertSwipeDismiss;

  /// Payment alerts: what a notification shows on the lock screen, with no amount or payee.
  ///
  /// In en, this message translates to:
  /// **'New payment'**
  String get alertPublicText;

  /// Balance-check alert title: the account holds more than Fincy saw arrive. amount is a rupee figure.
  ///
  /// In en, this message translates to:
  /// **'Fincy noticed {amount} more in {bank} ••{account}'**
  String alertBalanceMore(String amount, String bank, String account);

  /// Balance-check alert title: the account holds less than Fincy saw leave. amount is a rupee figure.
  ///
  /// In en, this message translates to:
  /// **'Fincy noticed {amount} less in {bank} ••{account}'**
  String alertBalanceLess(String amount, String bank, String account);

  /// Balance-check alert title when amounts are hidden: no amount, no direction.
  ///
  /// In en, this message translates to:
  /// **'Fincy noticed money in {bank} ••{account} it didn\'t see'**
  String alertBalanceHidden(String bank, String account);

  /// Balance-check alert body: tapping opens the Balance checks page.
  ///
  /// In en, this message translates to:
  /// **'Tap to check'**
  String get alertBalanceBody;

  /// Balance-check alert on the lock screen, with no amount or account.
  ///
  /// In en, this message translates to:
  /// **'Fincy · Balance check'**
  String get alertBalancePublic;

  /// Payment alerts: the notification body start when the payment has no category and no guess.
  ///
  /// In en, this message translates to:
  /// **'Not sorted yet'**
  String get alertNotSorted;

  /// Payment alerts: the notification title. The amount may be masked.
  ///
  /// In en, this message translates to:
  /// **'{amount} to {payee}'**
  String alertTitle(String amount, String payee);

  /// Payment alerts: the notification body when the payment already has a category.
  ///
  /// In en, this message translates to:
  /// **'Sorted as {category}'**
  String alertSortedAs(String category);

  /// Payment alerts: the notification body when Fincy only guesses the category.
  ///
  /// In en, this message translates to:
  /// **'Looks like {category}'**
  String alertLooksLike(String category);

  /// Payment alerts: notification button that accepts the suggested category without opening the app.
  ///
  /// In en, this message translates to:
  /// **'Yes, {category}'**
  String alertYes(String category);

  /// Payment alerts: notification action that splits the payment.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get alertSplit;

  /// Payment alerts: notification action that changes the payment's category.
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get alertChangeCategory;

  /// Home section and Full view: title of today's payments.
  ///
  /// In en, this message translates to:
  /// **'Today\'s transactions'**
  String get todayTitle;

  /// Today's transactions header: how many of today's payments are still in the deck and their total.
  ///
  /// In en, this message translates to:
  /// **'{n} left · {amount}'**
  String todayCount(int n, String amount);

  /// Today's card: a payment Fincy already sorted.
  ///
  /// In en, this message translates to:
  /// **'{category} · sorted by Fincy'**
  String todaySortedByFincy(String category);

  /// Today's card: a payment the user already sorted.
  ///
  /// In en, this message translates to:
  /// **'{category} · sorted by you'**
  String todaySortedByYou(String category);

  /// Today's card: pill that confirms the category a payment is already sorted into.
  ///
  /// In en, this message translates to:
  /// **'Looks right'**
  String get todayLooksRight;

  /// Snackbar after confirming a sorted payment.
  ///
  /// In en, this message translates to:
  /// **'{payee} is {category}.'**
  String todayAnsweredYes(String payee, String category);

  /// Today's Full view: title when no payment of today is left.
  ///
  /// In en, this message translates to:
  /// **'All caught up for today'**
  String get todayAllCaughtUp;

  /// Today's Full view: text under the all caught up title; n is how many payments were answered on this page.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{Nothing left from today. New payments show up here.} =1{1 payment sorted here. New payments show up here.} other{{n} payments sorted here. New payments show up here.}}'**
  String todayAllCaughtUpBody(int n);

  /// Today's Full view: screen-reader label of the close button.
  ///
  /// In en, this message translates to:
  /// **'Close Today\'s transactions'**
  String get todayCloseLabel;

  /// Settings switch title: a notification for each payment.
  ///
  /// In en, this message translates to:
  /// **'Payment alerts'**
  String get settingsPaymentAlerts;

  /// Settings: subtitle of the Payment alerts switch.
  ///
  /// In en, this message translates to:
  /// **'A notification for each payment, with Split and Change'**
  String get settingsPaymentAlertsSub;

  /// Snackbar when the system notification permission was refused while turning Payment alerts on.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications in Settings'**
  String get settingsPaymentAlertsDenied;

  /// Snackbar action that opens the app's system settings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get settingsPaymentAlertsOpen;

  /// Title of the short disclosure shown before the SMS receiver permission prompt, when turning Payment alerts on.
  ///
  /// In en, this message translates to:
  /// **'Read new bank SMS for alerts'**
  String get settingsPaymentAlertsSmsTitle;

  /// Button that continues to the system SMS permission prompt.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get settingsPaymentAlertsContinue;

  /// Subtitle of the Payment alerts switch while alerts are on but the SMS receiver permission is missing, so bank SMS cannot raise an alert with the app closed.
  ///
  /// In en, this message translates to:
  /// **'Alerts for bank SMS need SMS permission'**
  String get settingsPaymentAlertsNeedsSms;

  /// Action under the Payment alerts subtitle that asks for the SMS receiver permission (a short disclosure first, then the system prompt).
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get settingsPaymentAlertsAllow;

  /// Subtitle of the Payment alerts switch (Android) while alerts are on but Notification access is off, so alerts from app notifications and bank emails wait for the next background check.
  ///
  /// In en, this message translates to:
  /// **'Notification access is needed for instant alerts'**
  String get settingsPaymentAlertsNeedsAccess;

  /// Action under the Notification access subtitle of the Payment alerts switch: opens the Notification access disclosure, then Android's Notification access screen.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get settingsPaymentAlertsAllowAccess;

  /// Button on the Settings Notification access row that opens Android's Notification access screen (the disclosure first while access is off), so access can be switched on or off in one tap.
  ///
  /// In en, this message translates to:
  /// **'Open Notification access'**
  String get settingsNotificationAccessOpen;

  /// Notice on Home (Android) while payment alerts are on but Notification access is off.
  ///
  /// In en, this message translates to:
  /// **'Get instant payment alerts · Turn on Notification access'**
  String get homeNotifNudgeMessage;

  /// Button of the Notification access notice on Home: opens the Notification access disclosure, then Android's Notification access screen.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get homeNotifNudgeAction;

  /// Tooltip and spoken label of the close button on the Notification access notice on Home. It hides the notice for 7 days.
  ///
  /// In en, this message translates to:
  /// **'Hide for 7 days'**
  String get homeNotifNudgeDismiss;

  /// Payment popup: the reason the phone's unlock prompt shows before the popup works on a payment (app lock is on).
  ///
  /// In en, this message translates to:
  /// **'Unlock to continue'**
  String get popupUnlockReason;

  /// Payment popup: shown instead of the split form when nobody is signed in. A button to open Fincy follows.
  ///
  /// In en, this message translates to:
  /// **'Sign in to split'**
  String get popupSignInToSplit;

  /// Payment popup: shown instead of the category picker when nobody is signed in. A button to open Fincy follows.
  ///
  /// In en, this message translates to:
  /// **'Sign in to change the category'**
  String get popupSignInToChange;

  /// Payment popup: button that opens the app on the sign-in screen.
  ///
  /// In en, this message translates to:
  /// **'Open Fincy'**
  String get popupOpenFincy;

  /// Payment popup: a category answer could not be written.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again.'**
  String get popupSaveFailed;

  /// Payment popup: screen-reader label of the check mark shown after the payment was saved.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get popupDone;

  /// Payment popup: screen-reader label of the area outside the popup, which closes it.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get popupClose;

  /// A span of time written from one end to the other, for months (Sep–Nov 2026) and for days (3–20 Nov 2026). The en dash joins the two ends.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to}'**
  String periodRange(String from, String to);

  /// A day and a short month name, one end of a day span (3 Nov).
  ///
  /// In en, this message translates to:
  /// **'{day} {month}'**
  String periodDayMonth(int day, String month);

  /// Full view of one period (opened from the uncategorised line): title naming the period, such as Nov 2026 or Sep–Nov 2026.
  ///
  /// In en, this message translates to:
  /// **'Categorise {period}'**
  String justPaidPeriodTitle(String period);

  /// The slim warning line under a screen header: how many payments are not categorised in the period shown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} left to categorise in {period}'**
  String uncategorisedLineMessage(int count, String period);

  /// The uncategorised line: action that opens the Full view of the period's questions.
  ///
  /// In en, this message translates to:
  /// **'Categorise'**
  String get uncategorisedLineAction;

  /// Split step: title of the How to split screen.
  ///
  /// In en, this message translates to:
  /// **'How to split'**
  String get splitHowTitle;

  /// Split step: label above the chips that pick who paid.
  ///
  /// In en, this message translates to:
  /// **'Paid by'**
  String get splitPaidBy;

  /// Split sheet: summary of the default how-to-split choice.
  ///
  /// In en, this message translates to:
  /// **'Paid by you · split equally'**
  String get splitHowYouEqually;

  /// Split sheet: summary of the how-to-split choice, for example Paid by Asha · by exact amounts.
  ///
  /// In en, this message translates to:
  /// **'Paid by {payer} · {type}'**
  String splitHowSummary(String payer, String type);

  /// Split summary: the type word for an equal split.
  ///
  /// In en, this message translates to:
  /// **'split equally'**
  String get splitTypeEqually;

  /// Split summary: the type word for a split by exact amounts.
  ///
  /// In en, this message translates to:
  /// **'by exact amounts'**
  String get splitTypeExact;

  /// Split summary: the type word for a split by percentages.
  ///
  /// In en, this message translates to:
  /// **'by percentages'**
  String get splitTypePercent;

  /// Split summary: the type word for a split by shares.
  ///
  /// In en, this message translates to:
  /// **'by shares'**
  String get splitTypeShares;

  /// Split summary: the type word for an equal split with adjustments.
  ///
  /// In en, this message translates to:
  /// **'with adjustments'**
  String get splitTypeAdjust;

  /// Split step: screen-reader label of the = tab.
  ///
  /// In en, this message translates to:
  /// **'Equally'**
  String get splitTabEqually;

  /// Split step: screen-reader label of the rupee tab.
  ///
  /// In en, this message translates to:
  /// **'Exact amounts'**
  String get splitTabExact;

  /// Split step: screen-reader label of the percent tab.
  ///
  /// In en, this message translates to:
  /// **'Percentages'**
  String get splitTabPercent;

  /// Split step: label of the shares tab.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get splitTabShares;

  /// Split step: screen-reader label of the plus-minus tab.
  ///
  /// In en, this message translates to:
  /// **'Adjustments'**
  String get splitTabAdjust;

  /// Split step: money still to give out, for example ₹100 left.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String splitLeftPaise(String amount);

  /// Split step: money given out beyond the total, for example ₹100 over.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String splitOverPaise(String amount);

  /// Split step: percentage still to give out.
  ///
  /// In en, this message translates to:
  /// **'{percent}% left'**
  String splitLeftPercent(String percent);

  /// Split step: percentage given out beyond 100.
  ///
  /// In en, this message translates to:
  /// **'{percent}% over'**
  String splitOverPercent(String percent);

  /// Split step: shown when nobody has a share yet.
  ///
  /// In en, this message translates to:
  /// **'Give at least one person a share'**
  String get splitNeedShare;

  /// Split step: shown when an adjustment pushes a share below zero.
  ///
  /// In en, this message translates to:
  /// **'A share can\'t go below ₹0'**
  String get splitBelowZero;

  /// Split step: quick choice for two people, you paid and each pays half.
  ///
  /// In en, this message translates to:
  /// **'You paid, split equally'**
  String get splitQuickYouPaid;

  /// Split step: quick choice for two people, you paid and the other person owes the whole amount.
  ///
  /// In en, this message translates to:
  /// **'You are owed the full amount'**
  String get splitQuickYouOwed;

  /// Split step: quick choice for two people, the other person paid and each pays half.
  ///
  /// In en, this message translates to:
  /// **'{name} paid, split equally'**
  String splitQuickTheyPaid(String name);

  /// Split step: quick choice for two people, the other person paid and you owe the whole amount.
  ///
  /// In en, this message translates to:
  /// **'{name} is owed the full amount'**
  String splitQuickTheyOwed(String name);

  /// Split step: sub-line of a quick card, what the other person owes.
  ///
  /// In en, this message translates to:
  /// **'{name} owes {amount}'**
  String splitQuickOwes(String name, String amount);

  /// Split step: sub-line of a quick card, what you owe the other person.
  ///
  /// In en, this message translates to:
  /// **'You owe {amount}'**
  String splitQuickYouOwe(String amount);

  /// Split step: label above the orbs that pick who paid.
  ///
  /// In en, this message translates to:
  /// **'Who paid?'**
  String get splitWhoPaid;

  /// Split step: text tab for an equal split.
  ///
  /// In en, this message translates to:
  /// **'Equal'**
  String get splitTabEqualShort;

  /// Split step: text tab for exact rupee amounts.
  ///
  /// In en, this message translates to:
  /// **'Exact ₹'**
  String get splitTabExactShort;

  /// Split step: text tab for percentages.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get splitTabPercentShort;

  /// Split step: text tab for an equal split with adjustments.
  ///
  /// In en, this message translates to:
  /// **'Adjust'**
  String get splitTabAdjustShort;

  /// Split step: the meter above Done when the split adds up to the total.
  ///
  /// In en, this message translates to:
  /// **'Adds up to {amount}'**
  String splitAddsUp(String amount);

  /// Split step: label of a row's lock button; a locked amount stays put when the others rebalance.
  ///
  /// In en, this message translates to:
  /// **'Lock {name}\'s amount'**
  String splitLockRow(String name);

  /// Split step: label of a locked row's lock button.
  ///
  /// In en, this message translates to:
  /// **'Unlock {name}\'s amount'**
  String splitUnlockRow(String name);

  /// Split step: divider between the quick choices and the full set of ways to split.
  ///
  /// In en, this message translates to:
  /// **'More ways'**
  String get splitMoreWays;

  /// Split drawer: title when an existing split is being edited.
  ///
  /// In en, this message translates to:
  /// **'Edit split'**
  String get splitEditTitle;

  /// Split drawer: label of the date row, read by screen readers before the date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get splitDateLabel;

  /// Split drawer: the date row when the split is dated today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get splitDateToday;

  /// No description provided for @splitDatePaidMark.
  ///
  /// In en, this message translates to:
  /// **'the day you paid'**
  String get splitDatePaidMark;

  /// Split drawer: the date row when the split is dated yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get splitDateYesterday;

  /// Split drawer: the date row for an earlier day this year, like 6 Dec.
  ///
  /// In en, this message translates to:
  /// **'{day} {month}'**
  String splitDateDay(int day, String month);

  /// Split drawer: the date row for a day in another year, like 6 Dec 2025.
  ///
  /// In en, this message translates to:
  /// **'{day} {month} {year}'**
  String splitDateDayYear(int day, String month, int year);

  /// Split drawer: the note row when there is no note yet; tapping it opens a text field.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get splitAddNote;

  /// Split step: shown when someone not on Fincy has a share but another person is the payer.
  ///
  /// In en, this message translates to:
  /// **'People need to join Fincy before you can split with them.'**
  String get splitPayerNotOnFincy;

  /// No description provided for @splitShareCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 share} other{{count} shares}}'**
  String splitShareCount(int count);

  /// No description provided for @splitPadTyped.
  ///
  /// In en, this message translates to:
  /// **'You typed this'**
  String get splitPadTyped;

  /// No description provided for @splitPadShares.
  ///
  /// In en, this message translates to:
  /// **'Shares the rest'**
  String get splitPadShares;

  /// No description provided for @splitPadHint.
  ///
  /// In en, this message translates to:
  /// **'Tap an amount to work it out on the calculator.'**
  String get splitPadHint;

  /// No description provided for @splitPadClear.
  ///
  /// In en, this message translates to:
  /// **'Clear typed'**
  String get splitPadClear;

  /// No description provided for @splitPadRest.
  ///
  /// In en, this message translates to:
  /// **'Share the rest'**
  String get splitPadRest;

  /// No description provided for @splitPadNext.
  ///
  /// In en, this message translates to:
  /// **'Next person'**
  String get splitPadNext;

  /// No description provided for @splitPadMore.
  ///
  /// In en, this message translates to:
  /// **'More than a share'**
  String get splitPadMore;

  /// No description provided for @splitPadLess.
  ///
  /// In en, this message translates to:
  /// **'Less than a share'**
  String get splitPadLess;

  /// Split detail: heading over each share.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get splitsShares;

  /// Split receipt: opens the saved split.
  ///
  /// In en, this message translates to:
  /// **'View split'**
  String get splitsViewSplit;

  /// Split receipt: the heading after a save.
  ///
  /// In en, this message translates to:
  /// **'Split saved'**
  String get splitsSavedTitle;

  /// Payment popup split: the question.
  ///
  /// In en, this message translates to:
  /// **'Who is in?'**
  String get splitWhoIsIn;

  /// Payment popup split: changes the total.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get splitChangeAmount;

  /// Split who step: the tab of groups.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get splitWhoGroup;

  /// Split photo viewer: its title.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get splitsPhotoTitle;

  /// Photo viewer: this is the first photo.
  ///
  /// In en, this message translates to:
  /// **'First photo'**
  String get splitsPhotoFirst;

  /// Photo viewer: under First photo.
  ///
  /// In en, this message translates to:
  /// **'Shown on the split'**
  String get splitsPhotoShown;

  /// Photo viewer: moves this photo to the front.
  ///
  /// In en, this message translates to:
  /// **'Make first'**
  String get splitsPhotoMakeFirst;

  /// No description provided for @settleNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Your earlier try was saved, but the payments were not linked to it. Open the settle-up to link them.'**
  String get settleNotLinked;

  /// No description provided for @settleLinkPayments.
  ///
  /// In en, this message translates to:
  /// **'Link a payment'**
  String get settleLinkPayments;

  /// No description provided for @settleChangePayments.
  ///
  /// In en, this message translates to:
  /// **'Change payments'**
  String get settleChangePayments;

  /// No description provided for @groupSettingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get groupSettingsSave;

  /// Settle up: leads into the payment picking steps.
  ///
  /// In en, this message translates to:
  /// **'Paid with several payments or cash'**
  String get settleSeveral;

  /// Split step: button that confirms the how-to-split choice.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get splitDone;

  /// Split summary: how the payer is named when it is the user, lowercase, for example Paid by you · by shares.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get splitPayerYou;

  /// Split drawer header when the payment has no payee: the amount being split.
  ///
  /// In en, this message translates to:
  /// **'Split {amount}'**
  String splitAmountTitle(String amount);

  /// Confirmation title for deleting a split from a list: its name and amount.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{note}\" {amount}?'**
  String splitDeleteRowTitle(String note, String amount);

  /// Title of the long-press menu on a split row: its name and amount.
  ///
  /// In en, this message translates to:
  /// **'{note} · {amount}'**
  String splitRowMenuTitle(String note, String amount);

  /// Confirmation text for deleting an amount kept on this phone for someone not on Fincy.
  ///
  /// In en, this message translates to:
  /// **'It is removed from this phone only.'**
  String get splitDeleteLocalMessage;

  /// Shown when deleting a split from a list fails; the list is read again.
  ///
  /// In en, this message translates to:
  /// **'Could not delete that split. Try again.'**
  String get splitDeleteFailed;

  /// Split popup header: the amount being split and who it was paid to.
  ///
  /// In en, this message translates to:
  /// **'Split {amount} · {payee}'**
  String splitPopupTitle(String amount, String payee);

  /// Split popup: screen reader label of the pencil button that makes the amount editable.
  ///
  /// In en, this message translates to:
  /// **'Edit amount'**
  String get splitEditAmount;

  /// Split popup, pinned line for an equal split: how many share it and what each pays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}} · {amount} each'**
  String splitEachLine(int count, String amount);

  /// Split popup, pinned line for an equal split that does not divide evenly.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}} · about {amount} each'**
  String splitEachAboutLine(int count, String amount);

  /// Split popup, pinned line: what the others owe the user.
  ///
  /// In en, this message translates to:
  /// **'You get back {amount}'**
  String splitGetBackLine(String amount);

  /// Split popup, pinned line: what the user owes the person who paid.
  ///
  /// In en, this message translates to:
  /// **'You owe {amount}'**
  String splitOweLine(String amount);

  /// Split popup, pinned line: the user's share is 0 and someone else paid.
  ///
  /// In en, this message translates to:
  /// **'You\'re not in this split'**
  String get splitNotInSplitLine;

  /// Split form: the server refused the saved people, so the lists were refreshed.
  ///
  /// In en, this message translates to:
  /// **'People changed. Check and save again.'**
  String get splitPeopleChanged;

  /// Split form: shown when the user's own share is 0 and no group is picked.
  ///
  /// In en, this message translates to:
  /// **'Pick a group to add a split you\'re not part of'**
  String get splitPickGroupToSkipYou;

  /// Split popup: tooltip and screen reader label of the close button.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get splitsClose;

  /// Panel revealed by swiping a payment left, and the screen reader action that opens the split drawer.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get swipeSplitLabel;

  /// Under the amount of a split payment on a list row: the user's share is the amount, this is what the bank took.
  ///
  /// In en, this message translates to:
  /// **'of {paid}'**
  String txnRowOfPaid(String paid);

  /// Line on a split payment's page, no group.
  ///
  /// In en, this message translates to:
  /// **'Your share {share} of {paid}'**
  String txnYourShare(String share, String paid);

  /// Line on a payment's page when only part of the payment was split: the part that counts as the user's spend, the amount paid, and the user's share of the split.
  ///
  /// In en, this message translates to:
  /// **'Counts as {counted} of {paid}, your share {share}'**
  String txnPartShare(String counted, String paid, String share);

  /// The share line on a split payment's page followed by the group's name.
  ///
  /// In en, this message translates to:
  /// **'{line} · {group}'**
  String txnShareWithGroup(String line, String group);

  /// Splits: group settings title and the icon label
  ///
  /// In en, this message translates to:
  /// **'Group settings'**
  String get splitsGroupSettings;

  /// Splits: group settings, photo row label
  ///
  /// In en, this message translates to:
  /// **'Group photo'**
  String get splitsGroupPhotoLabel;

  /// Splits: group settings, remove the group photo
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get splitsRemovePhoto;

  /// Splits: group settings, remove icon label for a member
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String splitsRemoveMember(String name);

  /// Splits: remove a member dialog title
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String splitsRemoveMemberTitle(String name);

  /// Splits: remove a member dialog text
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer be in this group.'**
  String splitsRemoveMemberMessage(String name);

  /// Splits: remove a member dialog confirm
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get splitsRemoveConfirm;

  /// Splits: a member with a balance cannot be removed
  ///
  /// In en, this message translates to:
  /// **'{name} has an unsettled balance in this group. Settle up first.'**
  String splitsMemberUnsettled(String name);

  /// Splits: group settings, people invited but not joined
  ///
  /// In en, this message translates to:
  /// **'Invited'**
  String get splitsPendingInvites;

  /// Group settings: withdraw a pending invite
  ///
  /// In en, this message translates to:
  /// **'Cancel invite'**
  String get splitsCancelInvite;

  /// Splits: group settings, leave the group
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get splitsLeaveGroup;

  /// Splits: leave group dialog title
  ///
  /// In en, this message translates to:
  /// **'Leave {group}?'**
  String splitsLeaveTitle(String group);

  /// Splits: leave group dialog text
  ///
  /// In en, this message translates to:
  /// **'You will no longer see this group or its expenses.'**
  String get splitsLeaveMessage;

  /// Splits: leave group dialog confirm
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get splitsLeaveConfirm;

  /// Splits: group settings, delete the group
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get splitsDeleteGroup;

  /// Splits: delete group dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete {group}?'**
  String splitsDeleteGroupTitle(String group);

  /// Splits: delete group dialog text
  ///
  /// In en, this message translates to:
  /// **'The group and all its expenses are deleted for everyone. This cannot be undone.'**
  String get splitsDeleteGroupMessage;

  /// Splits: delete dialog confirm
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get splitsDeleteConfirm;

  /// Splits: a group with balances cannot be deleted
  ///
  /// In en, this message translates to:
  /// **'Everyone must be settled up before the group can be deleted.'**
  String get splitsGroupNotSettled;

  /// Splits: a person whose name is not known
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get splitsSomeone;

  /// Splits: split detail, who paid
  ///
  /// In en, this message translates to:
  /// **'Paid by {name}'**
  String splitsDetailPaidBy(String name);

  /// Splits: split detail, who added it and when
  ///
  /// In en, this message translates to:
  /// **'Added by {name} · {date}'**
  String splitsDetailAddedBy(String name, String date);

  /// Splits: split detail, who edited it last
  ///
  /// In en, this message translates to:
  /// **'Edited by {name}'**
  String splitsDetailEditedBy(String name);

  /// Splits: split detail, who deleted it
  ///
  /// In en, this message translates to:
  /// **'Deleted by {name}'**
  String splitsDetailDeletedBy(String name);

  /// Splits: split detail, edit action
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get splitsDetailEdit;

  /// Splits: split detail, delete action
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get splitsDetailDelete;

  /// Splits: delete split dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete this split?'**
  String get splitsDetailDeleteTitle;

  /// Splits: delete split dialog text
  ///
  /// In en, this message translates to:
  /// **'It is removed for everyone in it.'**
  String get splitsDetailDeleteMessage;

  /// Splits: split detail receipt, total line
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get splitsDetailTotal;

  /// Splits: split detail, photo count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo} other{{count} photos}}'**
  String splitsDetailPhotos(int count);

  /// Splits: split detail, share action
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get splitsDetailShare;

  /// Splits: first line of a split shared as text
  ///
  /// In en, this message translates to:
  /// **'{title}, {total}. Paid by {payer} on {date}.'**
  String splitsShareHeader(
    String title,
    String total,
    String payer,
    String date,
  );

  /// Splits: one person's share in a split shared as text
  ///
  /// In en, this message translates to:
  /// **'{name}: {amount}'**
  String splitsShareLine(String name, String amount);

  /// Splits shared as text: the sender's own share line when no name is saved.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get splitsShareMe;

  /// Splits shared as text: "Paid by me" when no name is saved.
  ///
  /// In en, this message translates to:
  /// **'me'**
  String get splitsShareMePayer;

  /// Splits: the user cannot leave a group with a balance
  ///
  /// In en, this message translates to:
  /// **'You have an unsettled balance in this group. Settle up first.'**
  String get splitsLeaveUnsettled;

  /// Splits: photo sheet, open the camera
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get splitsPhotoTake;

  /// Splits: photo sheet, pick a photo from the gallery
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get splitsPhotoGallery;

  /// Splits: the add tile in a split's photos, also the photo sheet title
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get splitsPhotoAdd;

  /// Splits: remove one photo from a split (tooltip)
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get splitsPhotoRemove;

  /// Splits: a photo did not upload; tap to try again (tooltip)
  ///
  /// In en, this message translates to:
  /// **'Retry upload'**
  String get splitsPhotoRetry;

  /// Splits: semantics for the progress ring on a photo being uploaded
  ///
  /// In en, this message translates to:
  /// **'Uploading photo'**
  String get splitsPhotoUploading;

  /// Splits: Save is blocked while a photo has not uploaded
  ///
  /// In en, this message translates to:
  /// **'A photo didn\'t upload. Retry or remove it.'**
  String get splitsPhotoFailed;

  /// Splits: the picker or camera failed
  ///
  /// In en, this message translates to:
  /// **'Could not open that photo.'**
  String get splitsPhotoPickFailed;

  /// A picked photo that did not upload
  ///
  /// In en, this message translates to:
  /// **'Could not upload that photo. Try again.'**
  String get splitsPhotoUploadFailed;

  /// Splits: a split's photo thumbnail (semantics); opens it full screen
  ///
  /// In en, this message translates to:
  /// **'Open photo'**
  String get splitsPhotoOpen;

  /// Splits: close the full-screen photo (tooltip)
  ///
  /// In en, this message translates to:
  /// **'Close photo'**
  String get splitsPhotoClose;

  /// Splits: new group and group settings, pick the group photo while it has none
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get splitsGroupPhotoAdd;

  /// Splits: group settings and new group, pick or change the group photo
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get splitsGroupPhotoChange;

  /// Add person sheet title
  ///
  /// In en, this message translates to:
  /// **'Add someone'**
  String get addPersonTitle;

  /// Add person sheet: search field label
  ///
  /// In en, this message translates to:
  /// **'Search people'**
  String get addPersonSearch;

  /// Add person sheet: opens the system contact picker
  ///
  /// In en, this message translates to:
  /// **'Pick from contacts'**
  String get addPersonContacts;

  /// Add person sheet: shows the name and number fields
  ///
  /// In en, this message translates to:
  /// **'Type a number'**
  String get addPersonType;

  /// Add person sheet: privacy note
  ///
  /// In en, this message translates to:
  /// **'Fincy checks the number you pick to see if they\'re on Fincy. Numbers of people not on Fincy stay on your phone.'**
  String get addPersonNote;

  /// Add person sheet: title when a contact has several numbers
  ///
  /// In en, this message translates to:
  /// **'Which number?'**
  String get addPersonNumberChoose;

  /// Add person sheet: button that looks the typed number up
  ///
  /// In en, this message translates to:
  /// **'Check number'**
  String get addPersonCheck;

  /// Add person sheet: empty search
  ///
  /// In en, this message translates to:
  /// **'No one matches.'**
  String get addPersonNoPeople;

  /// Add person sheet: lookup failed
  ///
  /// In en, this message translates to:
  /// **'Could not check that number. Try again.'**
  String get addPersonLookupFailed;

  /// Add person sheet: contact picker failed
  ///
  /// In en, this message translates to:
  /// **'Could not open your contacts. Type the number instead.'**
  String get addPersonPickFailed;

  /// A picked contact without a number
  ///
  /// In en, this message translates to:
  /// **'That contact has no phone number. Type it instead.'**
  String get addPersonNoNumber;

  /// Add person: shown after an invite or request was sent
  ///
  /// In en, this message translates to:
  /// **'Invite sent to {name}. They\'ll join once they accept.'**
  String addPersonInvited(String name);

  /// After a connection request (no group)
  ///
  /// In en, this message translates to:
  /// **'Request sent to {name}. You can split once they accept.'**
  String addPersonRequested(String name);

  /// Add person: row note for someone a request or invite was sent to and who has not answered yet
  ///
  /// In en, this message translates to:
  /// **'Invited, waiting'**
  String get addPersonInvitedWaiting;

  /// Add person: the person declined a day ago or less
  ///
  /// In en, this message translates to:
  /// **'You can invite {name} again 24 hours after the last invite was declined or cancelled.'**
  String addPersonDeclined(String name);

  /// Add person: already a member
  ///
  /// In en, this message translates to:
  /// **'{name} is already in this group.'**
  String addPersonAlreadyMember(String name);

  /// Add person: already connected
  ///
  /// In en, this message translates to:
  /// **'You and {name} are already connected.'**
  String addPersonConnected(String name);

  /// Add person: the number is the user's own
  ///
  /// In en, this message translates to:
  /// **'That is your own number.'**
  String get addPersonYourself;

  /// Invite to Fincy sheet title
  ///
  /// In en, this message translates to:
  /// **'Invite to Fincy'**
  String get inviteToFincyTitle;

  /// Invite message text
  ///
  /// In en, this message translates to:
  /// **'Hi {name}! {me} uses Fincy to split bills and track spending. Join me on Fincy: {link}'**
  String inviteToFincyMessage(String name, String me, String link);

  /// Invite to Fincy row
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get inviteViaSms;

  /// Invite to Fincy row
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get inviteViaWhatsApp;

  /// Invite to Fincy: channel tile
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get inviteViaEmail;

  /// Invite to Fincy: channel tile that copies the message
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get inviteViaCopy;

  /// Invite to Fincy: opens the share sheet
  ///
  /// In en, this message translates to:
  /// **'More ways'**
  String get inviteMoreWays;

  /// Invite to Fincy: header, the person being invited
  ///
  /// In en, this message translates to:
  /// **'Invite {name}'**
  String inviteName(String name);

  /// Invite to Fincy: the editable message field
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get inviteMessageLabel;

  /// Invite to Fincy row
  ///
  /// In en, this message translates to:
  /// **'Copy message'**
  String get inviteCopyMessage;

  /// Invite to Fincy: snackbar
  ///
  /// In en, this message translates to:
  /// **'Message copied'**
  String get inviteMessageCopied;

  /// Invite to Fincy: snackbar
  ///
  /// In en, this message translates to:
  /// **'Could not open that app.'**
  String get inviteOpenFailed;

  /// Split form: a person not on Fincy is in the split
  ///
  /// In en, this message translates to:
  /// **'{name} needs to join Fincy first. Invite them.'**
  String splitNeedsJoin(String name);

  /// Split form: opens the invite sheet
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get splitNeedsJoinAction;

  /// Invites card row
  ///
  /// In en, this message translates to:
  /// **'{inviter} invited you to {group}'**
  String invitesAddedYou(String inviter, String group);

  /// Invites card row
  ///
  /// In en, this message translates to:
  /// **'{inviter} wants to split with you'**
  String invitesWantsToSplit(String inviter);

  /// Invites card
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get invitesAccept;

  /// Invites card
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get invitesReject;

  /// Invites card: accepting failed because the group has the most members it can hold.
  ///
  /// In en, this message translates to:
  /// **'This group is full. Ask someone in it to make room.'**
  String get invitesGroupFull;

  /// Invites card error
  ///
  /// In en, this message translates to:
  /// **'Could not answer the invite. Try again.'**
  String get invitesFailed;

  /// Home banner: pending split invites
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 split invite} other{{count} split invites}}'**
  String homeInvitesBanner(int count);

  /// Group settings button
  ///
  /// In en, this message translates to:
  /// **'Add people'**
  String get splitsAddPeople;

  /// Person page: server splits with this person
  ///
  /// In en, this message translates to:
  /// **'Splits'**
  String get splitsPersonSplitsHeader;

  /// Invite message: the sender name when the profile has none
  ///
  /// In en, this message translates to:
  /// **'A friend'**
  String get inviteSenderFallback;

  /// Split drawer step header: who is in the split
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get splitStepWho;

  /// Split drawer step header: how it is divided
  ///
  /// In en, this message translates to:
  /// **'How'**
  String get splitStepHow;

  /// Split drawer step header: amount, date, note and photos
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get splitStepDetails;

  /// Split drawer: back to the previous step (button tooltip)
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get splitStepBack;

  /// Split drawer: go to the next step
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get splitsNext;

  /// Split drawer Who step: search field hint for groups
  ///
  /// In en, this message translates to:
  /// **'Search groups'**
  String get splitSearchGroups;

  /// Split drawer Who step: search field hint for people
  ///
  /// In en, this message translates to:
  /// **'Search people'**
  String get splitSearchPeople;

  /// Split drawer Who step: nothing matches the search
  ///
  /// In en, this message translates to:
  /// **'No match'**
  String get splitSearchNoMatch;

  /// Split drawer step header: pick the payment to split or enter an amount
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get splitStepPayment;

  /// Split drawer Payment step: search field hint
  ///
  /// In en, this message translates to:
  /// **'Search payments'**
  String get splitPaySearch;

  /// Split drawer Payment step: title of the list of recent payments
  ///
  /// In en, this message translates to:
  /// **'Recent payments'**
  String get splitPayRecent;

  /// Split drawer Payment step: no recent payment can be split
  ///
  /// In en, this message translates to:
  /// **'No recent payments to split.'**
  String get splitPayNone;

  /// Split drawer Payment step: switch to typing the amount by hand
  ///
  /// In en, this message translates to:
  /// **'Enter an amount instead'**
  String get splitPayEnterAmount;

  /// Split drawer Payment step: switch back to the list of payments
  ///
  /// In en, this message translates to:
  /// **'Pick a payment instead'**
  String get splitPayPick;

  /// New group: section title for the people to start with
  ///
  /// In en, this message translates to:
  /// **'Who\'s in?'**
  String get splitsWhosIn;

  /// New group: how many people are picked
  ///
  /// In en, this message translates to:
  /// **'{count} picked'**
  String splitsPickedCount(int count);

  /// New group: tag under a person who is on Fincy
  ///
  /// In en, this message translates to:
  /// **'On Fincy'**
  String get splitsOnFincy;

  /// New group: tile that adds a person from the contacts
  ///
  /// In en, this message translates to:
  /// **'Contacts'**
  String get splitsContactsTile;

  /// New group: tile that adds a person by phone number
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get splitsNumberTile;

  /// New group: button when people are picked
  ///
  /// In en, this message translates to:
  /// **'Create and invite {count}'**
  String splitsGroupCreateInvite(int count);

  /// Group page: what the user owes on an expense
  ///
  /// In en, this message translates to:
  /// **'you borrowed {amount}'**
  String splitsGroupBorrowed(String amount);

  /// Group page: what the user is owed on an expense they paid
  ///
  /// In en, this message translates to:
  /// **'you lent {amount}'**
  String splitsGroupLent(String amount);

  /// Group page: title of the sheet that picks who to settle with
  ///
  /// In en, this message translates to:
  /// **'Settle up with'**
  String get splitsGroupSettlePick;

  /// Person page: caption above the big figure
  ///
  /// In en, this message translates to:
  /// **'{name} owes you'**
  String splitsPersonOwesYou(String name);

  /// Person page: caption above the big figure
  ///
  /// In en, this message translates to:
  /// **'You owe {name}'**
  String splitsPersonYouOwe(String name);

  /// Person page: section title
  ///
  /// In en, this message translates to:
  /// **'Splits with {name}'**
  String splitsWithName(String name);

  /// Person page: group tag and date on a split row
  ///
  /// In en, this message translates to:
  /// **'{tag} · {date}'**
  String splitsTagDate(String tag, String date);

  /// No description provided for @settleTheyPaidYou.
  ///
  /// In en, this message translates to:
  /// **'{name} paid you'**
  String settleTheyPaidYou(String name);

  /// No description provided for @settleYouPaidThem.
  ///
  /// In en, this message translates to:
  /// **'You paid {name}'**
  String settleYouPaidThem(String name);

  /// No description provided for @settleOwesSettles.
  ///
  /// In en, this message translates to:
  /// **'{name} owes {amount}. This settles it.'**
  String settleOwesSettles(String name, String amount);

  /// No description provided for @settleYouOweSettles.
  ///
  /// In en, this message translates to:
  /// **'You owe {amount}. This settles it.'**
  String settleYouOweSettles(String amount);

  /// No description provided for @settleStaysOpen.
  ///
  /// In en, this message translates to:
  /// **'Out of {due}. {rest} stays open.'**
  String settleStaysOpen(String due, String rest);

  /// No description provided for @settleOverDue.
  ///
  /// In en, this message translates to:
  /// **'{extra} more than the {due} due. You will be asked about it.'**
  String settleOverDue(String extra, String due);

  /// No description provided for @settleHowReceived.
  ///
  /// In en, this message translates to:
  /// **'How did it reach you?'**
  String get settleHowReceived;

  /// No description provided for @settleHowPaid.
  ///
  /// In en, this message translates to:
  /// **'How did you pay?'**
  String get settleHowPaid;

  /// No description provided for @settleHowFrom.
  ///
  /// In en, this message translates to:
  /// **'{amount} from {name}'**
  String settleHowFrom(String amount, String name);

  /// No description provided for @settleHowTo.
  ///
  /// In en, this message translates to:
  /// **'{amount} to {name}'**
  String settleHowTo(String amount, String name);

  /// No description provided for @settleCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get settleCash;

  /// No description provided for @settleCashSub.
  ///
  /// In en, this message translates to:
  /// **'Just write it down'**
  String get settleCashSub;

  /// No description provided for @settleByBank.
  ///
  /// In en, this message translates to:
  /// **'UPI or bank'**
  String get settleByBank;

  /// No description provided for @settleByBankSub.
  ///
  /// In en, this message translates to:
  /// **'Pick it from your payments'**
  String get settleByBankSub;

  /// No description provided for @settleMix.
  ///
  /// In en, this message translates to:
  /// **'A mix'**
  String get settleMix;

  /// No description provided for @settleMixSub.
  ///
  /// In en, this message translates to:
  /// **'Part UPI, part cash, or several payments'**
  String get settleMixSub;

  /// No description provided for @settleCashPart.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get settleCashPart;

  /// No description provided for @settleUpiPart.
  ///
  /// In en, this message translates to:
  /// **'UPI, added by hand'**
  String get settleUpiPart;

  /// No description provided for @settleBankPart.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer, added by hand'**
  String get settleBankPart;

  /// No description provided for @settleCashSubPart.
  ///
  /// In en, this message translates to:
  /// **'Not from your payments'**
  String get settleCashSubPart;

  /// No description provided for @settleHandSubPart.
  ///
  /// In en, this message translates to:
  /// **'Written down only'**
  String get settleHandSubPart;

  /// No description provided for @settlePartOf.
  ///
  /// In en, this message translates to:
  /// **'Part of {amount}'**
  String settlePartOf(String amount);

  /// No description provided for @settlePartAll.
  ///
  /// In en, this message translates to:
  /// **'All of this payment'**
  String get settlePartAll;

  /// No description provided for @settlePartUsed.
  ///
  /// In en, this message translates to:
  /// **'Of {amount} · {used} used'**
  String settlePartUsed(String amount, String used);

  /// No description provided for @settleLeftToUse.
  ///
  /// In en, this message translates to:
  /// **'{amount} left to use'**
  String settleLeftToUse(String amount);

  /// No description provided for @settleChangeAmount.
  ///
  /// In en, this message translates to:
  /// **'Change amount, {amount}'**
  String settleChangeAmount(String amount);

  /// No description provided for @settleRemovePart.
  ///
  /// In en, this message translates to:
  /// **'Remove this part'**
  String get settleRemovePart;

  /// No description provided for @settlePartRemoved.
  ///
  /// In en, this message translates to:
  /// **'Part removed'**
  String get settlePartRemoved;

  /// No description provided for @settleUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get settleUndo;

  /// No description provided for @settleAddCash.
  ///
  /// In en, this message translates to:
  /// **'Add cash'**
  String get settleAddCash;

  /// No description provided for @settleAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Add payment'**
  String get settleAddPayment;

  /// No description provided for @settleAddOther.
  ///
  /// In en, this message translates to:
  /// **'Not in Fincy yet?'**
  String get settleAddOther;

  /// No description provided for @settleAddOtherSub.
  ///
  /// In en, this message translates to:
  /// **'Add it by hand, or as cash'**
  String get settleAddOtherSub;

  /// No description provided for @settleOtherTitle.
  ///
  /// In en, this message translates to:
  /// **'What was it?'**
  String get settleOtherTitle;

  /// No description provided for @settleOtherNote.
  ///
  /// In en, this message translates to:
  /// **'Fincy only writes it down. No money moves.'**
  String get settleOtherNote;

  /// No description provided for @settleUpiName.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get settleUpiName;

  /// No description provided for @settleBankName.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get settleBankName;

  /// No description provided for @settleRestAsCash.
  ///
  /// In en, this message translates to:
  /// **'Add {amount} as cash'**
  String settleRestAsCash(String amount);

  /// No description provided for @settleInParts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{in 1 part} other{in {count} parts}}'**
  String settleInParts(int count);

  /// No description provided for @settleDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} due'**
  String settleDue(String amount);

  /// No description provided for @settleNothingAdded.
  ///
  /// In en, this message translates to:
  /// **'Nothing added yet. Add how it was paid.'**
  String get settleNothingAdded;

  /// No description provided for @settleMoreThanOwedThem.
  ///
  /// In en, this message translates to:
  /// **'{extra} more than {name} owes. Next asks what it was.'**
  String settleMoreThanOwedThem(String extra, String name);

  /// No description provided for @settleMoreThanOwedYou.
  ///
  /// In en, this message translates to:
  /// **'{extra} more than you owe. Next asks what it was.'**
  String settleMoreThanOwedYou(String extra);

  /// No description provided for @settleNotCovered.
  ///
  /// In en, this message translates to:
  /// **'{short} of {target} is not covered. Add a part, or record only {sum}.'**
  String settleNotCovered(String short, String target, String sum);

  /// No description provided for @settleExactly.
  ///
  /// In en, this message translates to:
  /// **'This settles it exactly.'**
  String get settleExactly;

  /// No description provided for @settleAfter.
  ///
  /// In en, this message translates to:
  /// **'{state} after this.'**
  String settleAfter(String state);

  /// No description provided for @settleAllSquare.
  ///
  /// In en, this message translates to:
  /// **'All square'**
  String get settleAllSquare;

  /// No description provided for @settleTheyStillOwe.
  ///
  /// In en, this message translates to:
  /// **'{name} still owes you {amount}'**
  String settleTheyStillOwe(String name, String amount);

  /// No description provided for @settleYouStillOwe.
  ///
  /// In en, this message translates to:
  /// **'You still owe {name} {amount}'**
  String settleYouStillOwe(String name, String amount);

  /// No description provided for @settleTheyNowOwe.
  ///
  /// In en, this message translates to:
  /// **'{name} now owes you {amount}'**
  String settleTheyNowOwe(String name, String amount);

  /// No description provided for @settleYouNowOwe.
  ///
  /// In en, this message translates to:
  /// **'You now owe {name} {amount}'**
  String settleYouNowOwe(String name, String amount);

  /// No description provided for @settlePartTitle.
  ///
  /// In en, this message translates to:
  /// **'How much of it?'**
  String get settlePartTitle;

  /// No description provided for @settleCashTitle.
  ///
  /// In en, this message translates to:
  /// **'How much cash?'**
  String get settleCashTitle;

  /// No description provided for @settleHandTitle.
  ///
  /// In en, this message translates to:
  /// **'How much by {via}?'**
  String settleHandTitle(String via);

  /// No description provided for @settleTheRest.
  ///
  /// In en, this message translates to:
  /// **'The rest, {amount}'**
  String settleTheRest(String amount);

  /// No description provided for @settleAllOf.
  ///
  /// In en, this message translates to:
  /// **'All, {amount}'**
  String settleAllOf(String amount);

  /// No description provided for @settleNotUsed.
  ///
  /// In en, this message translates to:
  /// **'{amount} of it is not used here.'**
  String settleNotUsed(String amount);

  /// No description provided for @settleSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settleSave;

  /// No description provided for @settleExtraTitle.
  ///
  /// In en, this message translates to:
  /// **'The extra'**
  String get settleExtraTitle;

  /// No description provided for @settleExtraThem.
  ///
  /// In en, this message translates to:
  /// **'{extra} more than {name} owed. What was it?'**
  String settleExtraThem(String extra, String name);

  /// No description provided for @settleExtraYou.
  ///
  /// In en, this message translates to:
  /// **'{extra} more than you owed. What was it?'**
  String settleExtraYou(String extra);

  /// No description provided for @settleCarrySub.
  ///
  /// In en, this message translates to:
  /// **'Record all of it and carry the extra on the balance'**
  String get settleCarrySub;

  /// No description provided for @settleTrim.
  ///
  /// In en, this message translates to:
  /// **'Count only {amount}'**
  String settleTrim(String amount);

  /// No description provided for @settleTrimSub.
  ///
  /// In en, this message translates to:
  /// **'The extra stays outside this settle-up'**
  String get settleTrimSub;

  /// No description provided for @settleElse.
  ///
  /// In en, this message translates to:
  /// **'It was for something else'**
  String get settleElse;

  /// No description provided for @settleElseSub.
  ///
  /// In en, this message translates to:
  /// **'Count {amount} and note what the rest was'**
  String settleElseSub(String amount);

  /// No description provided for @settleElseField.
  ///
  /// In en, this message translates to:
  /// **'What was it for?'**
  String get settleElseField;

  /// No description provided for @settleConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Check and record'**
  String get settleConfirmTitle;

  /// No description provided for @settleAfterThis.
  ///
  /// In en, this message translates to:
  /// **'After this'**
  String get settleAfterThis;

  /// No description provided for @settleWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get settleWhen;

  /// No description provided for @settleRecordsOnly.
  ///
  /// In en, this message translates to:
  /// **'Fincy only records this. No money moves.'**
  String get settleRecordsOnly;

  /// No description provided for @settleRecord.
  ///
  /// In en, this message translates to:
  /// **'Record {amount}'**
  String settleRecord(String amount);

  /// No description provided for @settleNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get settleNext;

  /// No description provided for @settleRestNote.
  ///
  /// In en, this message translates to:
  /// **'The other {amount} was for: {why}'**
  String settleRestNote(String amount, String why);

  /// No description provided for @settleOutside.
  ///
  /// In en, this message translates to:
  /// **'The other {amount} is not part of this.'**
  String settleOutside(String amount);

  /// No description provided for @settleCashNote.
  ///
  /// In en, this message translates to:
  /// **'Cash {amount}'**
  String settleCashNote(String amount);

  /// No description provided for @settleUpiNote.
  ///
  /// In en, this message translates to:
  /// **'UPI added by hand {amount}'**
  String settleUpiNote(String amount);

  /// No description provided for @settleBankNote.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer added by hand {amount}'**
  String settleBankNote(String amount);

  /// No description provided for @settledWith.
  ///
  /// In en, this message translates to:
  /// **'Settled with {name}'**
  String settledWith(String name);

  /// No description provided for @settleUndone.
  ///
  /// In en, this message translates to:
  /// **'Settle-up removed. Nothing is recorded.'**
  String get settleUndone;

  /// No description provided for @settleUndoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not undo this. Delete it from the history.'**
  String get settleUndoFailed;

  /// No description provided for @settlePickedSuggestExact.
  ///
  /// In en, this message translates to:
  /// **'Exact match'**
  String get settlePickedSuggestExact;

  /// No description provided for @settlePickedSuggestName.
  ///
  /// In en, this message translates to:
  /// **'Same name'**
  String get settlePickedSuggestName;

  /// No description provided for @settleReceivedIn.
  ///
  /// In en, this message translates to:
  /// **'Received in {month}'**
  String settleReceivedIn(String month);

  /// No description provided for @settleSentIn.
  ///
  /// In en, this message translates to:
  /// **'Sent in {month}'**
  String settleSentIn(String month);

  /// No description provided for @settleHeroCount.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get settleHeroCount;

  /// No description provided for @settleHeroFree.
  ///
  /// In en, this message translates to:
  /// **'Free to use'**
  String get settleHeroFree;

  /// No description provided for @settleDates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get settleDates;

  /// No description provided for @settleFilter.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get settleFilter;

  /// No description provided for @settleAnyCategory.
  ///
  /// In en, this message translates to:
  /// **'Any category'**
  String get settleAnyCategory;

  /// No description provided for @settleChosen.
  ///
  /// In en, this message translates to:
  /// **'chosen'**
  String get settleChosen;

  /// No description provided for @settleToCover.
  ///
  /// In en, this message translates to:
  /// **'{amount} to cover'**
  String settleToCover(String amount);

  /// No description provided for @settleTickHint.
  ///
  /// In en, this message translates to:
  /// **'Tick one or more payments.'**
  String get settleTickHint;

  /// No description provided for @settleShort.
  ///
  /// In en, this message translates to:
  /// **'{amount} short. Add the rest next.'**
  String settleShort(String amount);

  /// No description provided for @settleOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than needed. Next, use only part.'**
  String settleOver(String amount);

  /// No description provided for @settleCovers.
  ///
  /// In en, this message translates to:
  /// **'Covers it exactly.'**
  String get settleCovers;

  /// No description provided for @settleOtherParts.
  ///
  /// In en, this message translates to:
  /// **'{amount} is already added in other parts.'**
  String settleOtherParts(String amount);

  /// No description provided for @settleChoosePayment.
  ///
  /// In en, this message translates to:
  /// **'Choose a payment'**
  String get settleChoosePayment;

  /// No description provided for @settleBackToParts.
  ///
  /// In en, this message translates to:
  /// **'Back to the parts'**
  String get settleBackToParts;

  /// No description provided for @settleUse.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use this payment} other{Use {count} payments}}'**
  String settleUse(int count);

  /// No description provided for @settleRecordedBy.
  ///
  /// In en, this message translates to:
  /// **'Recorded by'**
  String get settleRecordedBy;

  /// No description provided for @settleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete settle-up'**
  String get settleDelete;

  /// No description provided for @settleLinkedNote.
  ///
  /// In en, this message translates to:
  /// **'Which payments you linked stays on this phone. The part used here does not count as income.'**
  String get settleLinkedNote;

  /// No description provided for @splitGroupPeople.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String splitGroupPeople(int count);

  /// No description provided for @splitsPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Photo removed'**
  String get splitsPhotoRemoved;

  /// No description provided for @splitsPhotoUpTo.
  ///
  /// In en, this message translates to:
  /// **'Up to {max}'**
  String splitsPhotoUpTo(int max);

  /// No description provided for @splitsPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} added'**
  String splitsPhotoCount(int count, int max);

  /// No description provided for @splitsPhotoPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} of {total}'**
  String splitsPhotoPosition(int index, int total);

  /// No description provided for @splitsPhotoPrevious.
  ///
  /// In en, this message translates to:
  /// **'Photo before'**
  String get splitsPhotoPrevious;

  /// No description provided for @splitsPhotoNext.
  ///
  /// In en, this message translates to:
  /// **'Next photo'**
  String get splitsPhotoNext;

  /// Group and person history: a settle-up row title.
  ///
  /// In en, this message translates to:
  /// **'Settled {amount} · {date}'**
  String settleRowTitle(String amount, String date);

  /// Settle-up row subtitle: the user paid.
  ///
  /// In en, this message translates to:
  /// **'You paid {name}'**
  String settleRowPaid(String name);

  /// Settle-up row subtitle: the user was paid.
  ///
  /// In en, this message translates to:
  /// **'{name} paid you'**
  String settleRowReceived(String name);

  /// Settle-up detail receipt heading.
  ///
  /// In en, this message translates to:
  /// **'Settle-up'**
  String get settleDetailTitle;

  /// Settle-up detail: label of the payment on this phone.
  ///
  /// In en, this message translates to:
  /// **'Linked payment'**
  String get settleLinkedPayment;

  /// Settle-up detail: how much of the payment counted.
  ///
  /// In en, this message translates to:
  /// **'{amount} used'**
  String settleUsed(String amount);

  /// Settle-up detail: label of the note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get settleNote;

  /// Confirm title.
  ///
  /// In en, this message translates to:
  /// **'Delete this settle-up?'**
  String get settleDeleteTitle;

  /// Confirm message.
  ///
  /// In en, this message translates to:
  /// **'It is removed for both of you and the balance changes back. A linked payment counts in full again.'**
  String get settleDeleteMessage;

  /// Confirm message for a settle-up divided over groups.
  ///
  /// In en, this message translates to:
  /// **'This removes the whole settle-up, in every group it covered, for both of you. The balances change back.'**
  String get settleDeleteAllMessage;

  /// Settle-up row: no money moved, debts in different groups cancelled out.
  ///
  /// In en, this message translates to:
  /// **'Balances cancelled out'**
  String get settleCancelledOut;

  /// Settle-up detail: delete failed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete this. Try again.'**
  String get settleDeleteFailed;

  /// Settle page section title.
  ///
  /// In en, this message translates to:
  /// **'Pick a payment'**
  String get settlePickTitle;

  /// Settle page: label over the suggested payments.
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get settleSuggested;

  /// Settle page: search field label.
  ///
  /// In en, this message translates to:
  /// **'Search all payments'**
  String get settleSearchPayments;

  /// Settle page: nothing to pick.
  ///
  /// In en, this message translates to:
  /// **'No recent payments. Add it by hand, or as cash.'**
  String get settleNoPayments;

  /// Settle page: search found nothing.
  ///
  /// In en, this message translates to:
  /// **'No payment matches.'**
  String get settleNoMatch;

  /// Settle-up row subtitle in a group when the user is not a party.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to}'**
  String settleRowFromTo(String from, String to);

  /// Transaction page and row: a payment linked to a settle-up.
  ///
  /// In en, this message translates to:
  /// **'Settle-up {amount}'**
  String txnSettleUp(String amount);

  /// Transaction page: opening the settle-up behind a linked payment failed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this settle-up. Try again.'**
  String get settleOpenFailed;

  /// Transaction page: the linked settle-up was deleted, so the link was cleared.
  ///
  /// In en, this message translates to:
  /// **'That settle-up was removed. The payment counts in full again.'**
  String get settleLinkCleared;

  /// Transaction page: title of the dialog when the linked settle-up cannot be found.
  ///
  /// In en, this message translates to:
  /// **'Settle-up not found'**
  String get settleLinkMissingTitle;

  /// Transaction page: message of that dialog.
  ///
  /// In en, this message translates to:
  /// **'This settle-up is no longer there. Remove the link so the payment counts in full again.'**
  String get settleLinkMissingMessage;

  /// Transaction page: button that clears the link between a payment and a settle-up.
  ///
  /// In en, this message translates to:
  /// **'Remove link'**
  String get settleRemoveLink;

  /// Split drawer, Payment step: segmented choice to pick a payment from the list.
  ///
  /// In en, this message translates to:
  /// **'Pick a payment'**
  String get splitPayModePick;

  /// Split drawer, Payment step: segmented choice to type an amount by hand.
  ///
  /// In en, this message translates to:
  /// **'Enter amount'**
  String get splitPayModeEnter;

  /// Split drawer, Who step: under the name of a person on the split who is no longer in its group.
  ///
  /// In en, this message translates to:
  /// **'Left group'**
  String get splitsLeftGroup;

  /// Person page and Overview menu: removes someone kept only on this phone.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String splitsRemovePerson(String name);

  /// Confirmation title for removing someone kept only on this phone.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String splitsRemovePersonTitle(String name);

  /// Confirmation text for removing someone kept only on this phone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing else is kept for them on this phone. This can\'t be undone.} =1{Their 1 entry on this phone is deleted. This can\'t be undone.} other{Their {count} entries on this phone are deleted. This can\'t be undone.}}'**
  String splitsRemovePersonMessage(int count);

  /// Confirm button for removing someone kept only on this phone.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get splitsRemovePersonConfirm;

  /// Balance gap notice and row: the account holds more than Fincy saw arrive. amount is a rupee figure, bank the bank name, account the last digits.
  ///
  /// In en, this message translates to:
  /// **'{amount} more in {bank} ••{account} than Fincy saw. Money received?'**
  String balanceGapReceived(String amount, String bank, String account);

  /// Balance gap notice and row: the account holds less than Fincy saw leave. amount is a rupee figure, bank the bank name, account the last digits.
  ///
  /// In en, this message translates to:
  /// **'{amount} less in {bank} ••{account} than Fincy saw. Money spent?'**
  String balanceGapSpent(String amount, String bank, String account);

  /// Balance gap: the span between the two balance messages. from and to are an IST date and time such as 12 Dec, 3:10 pm.
  ///
  /// In en, this message translates to:
  /// **'Between {from} and {to}'**
  String balanceGapWindow(String from, String to);

  /// Balance gap button: opens Add with the missing amount, date and account filled in.
  ///
  /// In en, this message translates to:
  /// **'Add it'**
  String get balanceGapAdd;

  /// Balance gap button: hides that gap for good.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get balanceGapNotNow;

  /// Title of the page that shows the newest balance gap.
  ///
  /// In en, this message translates to:
  /// **'Balance checks'**
  String get balanceChecksTitle;

  /// Button on the Balance checks page: opens the bank statement import.
  ///
  /// In en, this message translates to:
  /// **'Import statement'**
  String get balanceChecksImport;

  /// Balance checks page: title when no gap is open.
  ///
  /// In en, this message translates to:
  /// **'Nothing to check'**
  String get balanceChecksEmptyTitle;

  /// Balance checks page: message when no gap is open.
  ///
  /// In en, this message translates to:
  /// **'Fincy has no new balance gaps to show.'**
  String get balanceChecksEmpty;

  /// Settings row: opens the bank statement import.
  ///
  /// In en, this message translates to:
  /// **'Import statement'**
  String get settingsStatement;

  /// Title of the bank statement import page.
  ///
  /// In en, this message translates to:
  /// **'Import statement'**
  String get statementImportTitle;

  /// Statement import: button that opens the file picker.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF'**
  String get statementImportPick;

  /// Statement import: shown while the PDF is read.
  ///
  /// In en, this message translates to:
  /// **'Reading your statement…'**
  String get statementImportReading;

  /// Statement import: title when the PDF has no text.
  ///
  /// In en, this message translates to:
  /// **'This PDF is a scan'**
  String get statementImportScanTitle;

  /// Statement import: message when the PDF has no text layer.
  ///
  /// In en, this message translates to:
  /// **'Fincy can read only statements downloaded from your bank.'**
  String get statementImportScan;

  /// Statement import: title when the PDF cannot be read as a statement.
  ///
  /// In en, this message translates to:
  /// **'Fincy couldn\'t read this statement'**
  String get statementImportUnreadableTitle;

  /// Statement import: message under the unreadable title.
  ///
  /// In en, this message translates to:
  /// **'Try a statement PDF downloaded from your bank\'s app or website.'**
  String get statementImportUnreadable;

  /// Statement import: button on an error, picks a different file.
  ///
  /// In en, this message translates to:
  /// **'Choose another PDF'**
  String get statementImportTryAgain;

  /// Dialog title: the PDF is locked.
  ///
  /// In en, this message translates to:
  /// **'This statement has a password'**
  String get statementPasswordTitle;

  /// Dialog message: asks for the PDF password.
  ///
  /// In en, this message translates to:
  /// **'Banks often use your birth date or customer number. It is used once and not kept.'**
  String get statementPasswordBody;

  /// Dialog error: the PDF password was wrong.
  ///
  /// In en, this message translates to:
  /// **'That password did not work. Try again.'**
  String get statementPasswordWrong;

  /// Dialog field hint: the PDF password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get statementPasswordHint;

  /// Dialog button: tries the password.
  ///
  /// In en, this message translates to:
  /// **'Open statement'**
  String get statementPasswordOpen;

  /// Statement preview: bank row when the statement names no known bank.
  ///
  /// In en, this message translates to:
  /// **'Choose your bank'**
  String get statementBankChoose;

  /// Title of the bank list sheet in the statement preview.
  ///
  /// In en, this message translates to:
  /// **'Which bank?'**
  String get statementBankSheetTitle;

  /// Statement preview: account field hint.
  ///
  /// In en, this message translates to:
  /// **'Last 4 digits of the account'**
  String get statementAccountHint;

  /// Statement preview: account field label for screen readers.
  ///
  /// In en, this message translates to:
  /// **'Account ending'**
  String get statementAccountLabel;

  /// Statement preview: the first and last day of the statement.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String statementPeriod(String from, String to);

  /// Statement preview: rows that failed the balance check, appended to the counts line.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row couldn\'t be read} other{{count} rows couldn\'t be read}}'**
  String statementUnreadableRows(int count);

  /// Statement preview: message when no row is new.
  ///
  /// In en, this message translates to:
  /// **'Everything in this statement is already in Fincy.'**
  String get statementNothingNew;

  /// Statement preview: button that adds the new rows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 payment} other{Add {count} payments}}'**
  String statementAdd(int count);

  /// Snack after a statement import.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 payment from your statement} other{Added {count} payments from your statement}}'**
  String statementAdded(int count);

  /// Statement import: shown while rows are added.
  ///
  /// In en, this message translates to:
  /// **'Adding payments…'**
  String get statementImporting;

  /// Settings: statement import row, subtitle.
  ///
  /// In en, this message translates to:
  /// **'Add the payments Fincy missed from a bank statement PDF. Fincy reads it on this phone and keeps nothing of the file.'**
  String get statementSettingsBody;

  /// Snack when adding the statement's payments failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add the payments. Try again.'**
  String get statementImportFailed;

  /// Statement preview: error line when the counts could not be worked out.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check this statement. Try again.'**
  String get statementPreviewFailed;

  /// Transaction More menu: change the name and note of a hand-added entry.
  ///
  /// In en, this message translates to:
  /// **'Edit name and note'**
  String get txnEditEntry;

  /// More sheet: delete an entry the user added by hand.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get txnDeleteEntry;

  /// Confirm dialog title for deleting a hand-added entry.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get txnDeleteEntryTitle;

  /// Confirm dialog body for deleting a hand-added entry.
  ///
  /// In en, this message translates to:
  /// **'It is removed from every screen and total.'**
  String get txnDeleteEntryMessage;

  /// Confirm dialog body for deleting a hand-added entry that has copies linked to it.
  ///
  /// In en, this message translates to:
  /// **'It and the copies linked to it are removed from every screen and total.'**
  String get txnDeleteEntryWithCopiesMessage;

  /// Confirm dialog button that deletes the entry.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get txnDeleteEntryConfirm;

  /// Snack after a hand-added entry was deleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get txnEntryDeleted;

  /// Dialog title when an entry with a split cannot be deleted yet.
  ///
  /// In en, this message translates to:
  /// **'Delete its split first'**
  String get txnDeleteSplitFirstTitle;

  /// Dialog body when an entry with a split cannot be deleted yet.
  ///
  /// In en, this message translates to:
  /// **'This entry has a split. Delete the split, then delete the entry.'**
  String get txnDeleteSplitFirstMessage;

  /// Dialog button that opens the entry's split.
  ///
  /// In en, this message translates to:
  /// **'Open split'**
  String get txnOpenSplit;

  /// Title of the Budgets empty state when a budget can be suggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested: {amount} a month'**
  String budgetSuggestTitle(String amount);

  /// Where the suggested budget comes from.
  ///
  /// In en, this message translates to:
  /// **'{months, plural, =1{Based on 1 month of your spending} other{Based on your last {months} months}}'**
  String budgetSuggestBasis(int months);

  /// Button that sets the suggested budget in one tap.
  ///
  /// In en, this message translates to:
  /// **'Set this budget'**
  String get budgetSuggestSet;

  /// Button that opens New budget from a suggestion.
  ///
  /// In en, this message translates to:
  /// **'Choose another amount'**
  String get budgetSuggestOther;

  /// End of the SMS import when nothing was found.
  ///
  /// In en, this message translates to:
  /// **'No bank payments found'**
  String get importNoneTitle;

  /// Under the no-payments title.
  ///
  /// In en, this message translates to:
  /// **'Fincy did not find any bank payment messages it can read on this phone.'**
  String get importNoneBody;

  /// Next step: link Gmail.
  ///
  /// In en, this message translates to:
  /// **'Link Gmail'**
  String get importNoneGmail;

  /// Next step: request a bank Fincy cannot read.
  ///
  /// In en, this message translates to:
  /// **'Ask for your bank'**
  String get importNoneBank;

  /// Quiet link after an import that could not read some senders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sender could not be read. Ask for your bank} other{{count} senders could not be read. Ask for your bank}}'**
  String importUnreadLine(int count);

  /// More sheet: link another payment that is this same one.
  ///
  /// In en, this message translates to:
  /// **'Same as another payment'**
  String get txnSamePayment;

  /// More sheet: take back the link, so every copy counts again.
  ///
  /// In en, this message translates to:
  /// **'Not the same payment'**
  String get txnNotSamePayment;

  /// Title of the sheet that picks the other reading of a payment.
  ///
  /// In en, this message translates to:
  /// **'Which one is the same payment?'**
  String get samePaymentTitle;

  /// Message in the same-payment sheet when there is nothing to pick.
  ///
  /// In en, this message translates to:
  /// **'No other payment of this amount within 7 days.'**
  String get samePaymentNone;

  /// Spoken label and tooltip of the button that picks a payment.
  ///
  /// In en, this message translates to:
  /// **'Link as the same payment'**
  String get samePaymentPick;

  /// Snackbar after two payments are linked.
  ///
  /// In en, this message translates to:
  /// **'Linked. Counted once.'**
  String get samePaymentLinked;

  /// Snackbar after the link is taken back.
  ///
  /// In en, this message translates to:
  /// **'They are separate payments again.'**
  String get samePaymentUnlinked;

  /// Snackbar when two payments cannot be linked.
  ///
  /// In en, this message translates to:
  /// **'Both have a split, settle-up or linked group. Remove one first.'**
  String get samePaymentBothTied;

  /// A category and its subcategory, as shown on a payment.
  ///
  /// In en, this message translates to:
  /// **'{category} · {subcategory}'**
  String categoryWithSubcategory(String category, String subcategory);

  /// Transactions filter pill and spending breakdown row: the payments of a category that have no subcategory.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get subcategoryNotSet;

  /// Chip that picks the category with no subcategory.
  ///
  /// In en, this message translates to:
  /// **'Just {category}'**
  String subcategoryJust(String category);

  /// Chip that adds a subcategory.
  ///
  /// In en, this message translates to:
  /// **'+ Add'**
  String get subcategoryAdd;

  /// Button that adds a subcategory in Settings.
  ///
  /// In en, this message translates to:
  /// **'Add subcategory'**
  String get subcategoryAddAction;

  /// Title of the sheet that adds a subcategory.
  ///
  /// In en, this message translates to:
  /// **'New subcategory'**
  String get subcategoryNewTitle;

  /// Title of the sheet that renames a subcategory.
  ///
  /// In en, this message translates to:
  /// **'Rename subcategory'**
  String get subcategoryEditTitle;

  /// Tooltip of the button that opens a category's subcategories.
  ///
  /// In en, this message translates to:
  /// **'Subcategories of {name}'**
  String subcategoryListTooltip(String name);

  /// Shown for a category with no subcategories.
  ///
  /// In en, this message translates to:
  /// **'No subcategories yet.'**
  String get subcategoryEmpty;

  /// Warning before a subcategory is deleted.
  ///
  /// In en, this message translates to:
  /// **'Its payments and rules stay in {category}.'**
  String subcategoryDeleteMessage(String category);

  /// Button that confirms deleting a subcategory.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get subcategoryDeleteAction;

  /// Subcategory delivery of the food category.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get subFoodDelivery;

  /// Subcategory restaurant of the food category.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get subFoodRestaurant;

  /// Subcategory cafe of the food category.
  ///
  /// In en, this message translates to:
  /// **'Cafe'**
  String get subFoodCafe;

  /// Subcategory snacks of the food category.
  ///
  /// In en, this message translates to:
  /// **'Snacks & sweets'**
  String get subFoodSnacks;

  /// Subcategory quick_delivery of the groceries category.
  ///
  /// In en, this message translates to:
  /// **'Quick delivery'**
  String get subGroceriesQuickDelivery;

  /// Subcategory fruit_veg of the groceries category.
  ///
  /// In en, this message translates to:
  /// **'Fruit & vegetables'**
  String get subGroceriesFruitVeg;

  /// Subcategory dairy of the groceries category.
  ///
  /// In en, this message translates to:
  /// **'Milk & dairy'**
  String get subGroceriesDairy;

  /// Subcategory meat_fish of the groceries category.
  ///
  /// In en, this message translates to:
  /// **'Meat & fish'**
  String get subGroceriesMeatFish;

  /// Subcategory auto of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get subTransportAuto;

  /// Subcategory cab of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Cab'**
  String get subTransportCab;

  /// Subcategory bike_taxi of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Bike taxi'**
  String get subTransportBikeTaxi;

  /// Subcategory metro of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Metro'**
  String get subTransportMetro;

  /// Subcategory bus of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Bus'**
  String get subTransportBus;

  /// Subcategory train of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Train'**
  String get subTransportTrain;

  /// Subcategory parking_toll of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Parking & toll'**
  String get subTransportParkingToll;

  /// Subcategory rental of the transport category.
  ///
  /// In en, this message translates to:
  /// **'Rental'**
  String get subTransportRental;

  /// Subcategory petrol of the fuel category.
  ///
  /// In en, this message translates to:
  /// **'Petrol'**
  String get subFuelPetrol;

  /// Subcategory diesel of the fuel category.
  ///
  /// In en, this message translates to:
  /// **'Diesel'**
  String get subFuelDiesel;

  /// Subcategory cng of the fuel category.
  ///
  /// In en, this message translates to:
  /// **'CNG'**
  String get subFuelCng;

  /// Subcategory ev_charging of the fuel category.
  ///
  /// In en, this message translates to:
  /// **'EV charging'**
  String get subFuelEvCharging;

  /// Subcategory clothes of the shopping category.
  ///
  /// In en, this message translates to:
  /// **'Clothes & shoes'**
  String get subShoppingClothes;

  /// Subcategory electronics of the shopping category.
  ///
  /// In en, this message translates to:
  /// **'Electronics'**
  String get subShoppingElectronics;

  /// Subcategory home of the shopping category.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get subShoppingHome;

  /// Subcategory jewellery of the shopping category.
  ///
  /// In en, this message translates to:
  /// **'Jewellery'**
  String get subShoppingJewellery;

  /// Subcategory online of the shopping category.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get subShoppingOnline;

  /// Subcategory house of the rent category.
  ///
  /// In en, this message translates to:
  /// **'House rent'**
  String get subRentHouse;

  /// Subcategory pg_hostel of the rent category.
  ///
  /// In en, this message translates to:
  /// **'PG & hostel'**
  String get subRentPgHostel;

  /// Subcategory maintenance of the rent category.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get subRentMaintenance;

  /// Subcategory deposit of the rent category.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get subRentDeposit;

  /// Subcategory electricity of the utilities category.
  ///
  /// In en, this message translates to:
  /// **'Electricity'**
  String get subUtilitiesElectricity;

  /// Subcategory water of the utilities category.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get subUtilitiesWater;

  /// Subcategory gas of the utilities category.
  ///
  /// In en, this message translates to:
  /// **'Gas'**
  String get subUtilitiesGas;

  /// Subcategory video of the subscriptions category.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get subSubscriptionsVideo;

  /// Subcategory music of the subscriptions category.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get subSubscriptionsMusic;

  /// Subcategory apps of the subscriptions category.
  ///
  /// In en, this message translates to:
  /// **'Apps & software'**
  String get subSubscriptionsApps;

  /// Subcategory news of the subscriptions category.
  ///
  /// In en, this message translates to:
  /// **'News & reading'**
  String get subSubscriptionsNews;

  /// Subcategory movies of the entertainment category.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get subEntertainmentMovies;

  /// Subcategory games of the entertainment category.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get subEntertainmentGames;

  /// Subcategory events of the entertainment category.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get subEntertainmentEvents;

  /// Subcategory outings of the entertainment category.
  ///
  /// In en, this message translates to:
  /// **'Outings'**
  String get subEntertainmentOutings;

  /// Subcategory flights of the travel category.
  ///
  /// In en, this message translates to:
  /// **'Flights'**
  String get subTravelFlights;

  /// Subcategory hotels of the travel category.
  ///
  /// In en, this message translates to:
  /// **'Hotels'**
  String get subTravelHotels;

  /// Subcategory train of the travel category.
  ///
  /// In en, this message translates to:
  /// **'Train'**
  String get subTravelTrain;

  /// Subcategory bus of the travel category.
  ///
  /// In en, this message translates to:
  /// **'Bus'**
  String get subTravelBus;

  /// Subcategory tours of the travel category.
  ///
  /// In en, this message translates to:
  /// **'Tours'**
  String get subTravelTours;

  /// Subcategory doctor of the health category.
  ///
  /// In en, this message translates to:
  /// **'Doctor'**
  String get subHealthDoctor;

  /// Subcategory medicine of the health category.
  ///
  /// In en, this message translates to:
  /// **'Medicine'**
  String get subHealthMedicine;

  /// Subcategory tests of the health category.
  ///
  /// In en, this message translates to:
  /// **'Tests'**
  String get subHealthTests;

  /// Subcategory hospital of the health category.
  ///
  /// In en, this message translates to:
  /// **'Hospital'**
  String get subHealthHospital;

  /// Subcategory mutual_funds of the investments category.
  ///
  /// In en, this message translates to:
  /// **'Mutual funds'**
  String get subInvestmentsMutualFunds;

  /// Subcategory stocks of the investments category.
  ///
  /// In en, this message translates to:
  /// **'Stocks'**
  String get subInvestmentsStocks;

  /// Subcategory gold of the investments category.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get subInvestmentsGold;

  /// Subcategory deposits of the investments category.
  ///
  /// In en, this message translates to:
  /// **'Deposits'**
  String get subInvestmentsDeposits;

  /// Subcategory mobile of the phone_internet category.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get subPhoneInternetMobile;

  /// Subcategory broadband of the phone_internet category.
  ///
  /// In en, this message translates to:
  /// **'Broadband'**
  String get subPhoneInternetBroadband;

  /// Subcategory tv of the phone_internet category.
  ///
  /// In en, this message translates to:
  /// **'TV & DTH'**
  String get subPhoneInternetTv;

  /// Subcategory fees of the education category.
  ///
  /// In en, this message translates to:
  /// **'Fees'**
  String get subEducationFees;

  /// Subcategory courses of the education category.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get subEducationCourses;

  /// Subcategory books of the education category.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get subEducationBooks;

  /// Subcategory salon of the personal_care category.
  ///
  /// In en, this message translates to:
  /// **'Salon'**
  String get subPersonalCareSalon;

  /// Subcategory spa of the personal_care category.
  ///
  /// In en, this message translates to:
  /// **'Spa'**
  String get subPersonalCareSpa;

  /// Subcategory cosmetics of the personal_care category.
  ///
  /// In en, this message translates to:
  /// **'Cosmetics'**
  String get subPersonalCareCosmetics;

  /// Subcategory gym of the fitness category.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get subFitnessGym;

  /// Subcategory sports of the fitness category.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get subFitnessSports;

  /// Subcategory yoga of the fitness category.
  ///
  /// In en, this message translates to:
  /// **'Yoga'**
  String get subFitnessYoga;

  /// Subcategory repairs of the home_care category.
  ///
  /// In en, this message translates to:
  /// **'Repairs'**
  String get subHomeCareRepairs;

  /// Subcategory furniture of the home_care category.
  ///
  /// In en, this message translates to:
  /// **'Furniture'**
  String get subHomeCareFurniture;

  /// Subcategory appliances of the home_care category.
  ///
  /// In en, this message translates to:
  /// **'Appliances'**
  String get subHomeCareAppliances;

  /// Subcategory maid of the household_help category.
  ///
  /// In en, this message translates to:
  /// **'Maid'**
  String get subHouseholdHelpMaid;

  /// Subcategory cook of the household_help category.
  ///
  /// In en, this message translates to:
  /// **'Cook'**
  String get subHouseholdHelpCook;

  /// Subcategory laundry of the household_help category.
  ///
  /// In en, this message translates to:
  /// **'Laundry'**
  String get subHouseholdHelpLaundry;

  /// Subcategory service of the vehicle category.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get subVehicleService;

  /// Subcategory wash of the vehicle category.
  ///
  /// In en, this message translates to:
  /// **'Wash'**
  String get subVehicleWash;

  /// Subcategory parts of the vehicle category.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get subVehicleParts;

  /// Subcategory school of the kids category.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get subKidsSchool;

  /// Subcategory toys of the kids category.
  ///
  /// In en, this message translates to:
  /// **'Toys'**
  String get subKidsToys;

  /// Subcategory childcare of the kids category.
  ///
  /// In en, this message translates to:
  /// **'Childcare'**
  String get subKidsChildcare;

  /// Subcategory food of the pets category.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get subPetsFood;

  /// Subcategory vet of the pets category.
  ///
  /// In en, this message translates to:
  /// **'Vet'**
  String get subPetsVet;

  /// Subcategory grooming of the pets category.
  ///
  /// In en, this message translates to:
  /// **'Grooming'**
  String get subPetsGrooming;

  /// Subcategory health of the insurance category.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get subInsuranceHealth;

  /// Subcategory life of the insurance category.
  ///
  /// In en, this message translates to:
  /// **'Life'**
  String get subInsuranceLife;

  /// Subcategory vehicle of the insurance category.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get subInsuranceVehicle;

  /// Subcategory home of the loan_emi category.
  ///
  /// In en, this message translates to:
  /// **'Home loan'**
  String get subLoanEmiHome;

  /// Subcategory vehicle of the loan_emi category.
  ///
  /// In en, this message translates to:
  /// **'Vehicle loan'**
  String get subLoanEmiVehicle;

  /// Subcategory personal of the loan_emi category.
  ///
  /// In en, this message translates to:
  /// **'Personal loan'**
  String get subLoanEmiPersonal;

  /// Subcategory card of the loan_emi category.
  ///
  /// In en, this message translates to:
  /// **'Card EMI'**
  String get subLoanEmiCard;

  /// Subcategory income_tax of the taxes_fees category.
  ///
  /// In en, this message translates to:
  /// **'Income tax'**
  String get subTaxesFeesIncomeTax;

  /// Subcategory bank_charges of the taxes_fees category.
  ///
  /// In en, this message translates to:
  /// **'Bank charges'**
  String get subTaxesFeesBankCharges;

  /// Subcategory fines of the taxes_fees category.
  ///
  /// In en, this message translates to:
  /// **'Fines'**
  String get subTaxesFeesFines;

  /// Title of the calculator sheet and label of the calculator key and button.
  ///
  /// In en, this message translates to:
  /// **'Calculator'**
  String get calcTitle;

  /// Screen reader label of the backspace key.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get calcDelete;

  /// Screen reader label of the ÷ key.
  ///
  /// In en, this message translates to:
  /// **'Divide'**
  String get calcDivide;

  /// Screen reader label of the × key.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get calcMultiply;

  /// Screen reader label of the − key.
  ///
  /// In en, this message translates to:
  /// **'Subtract'**
  String get calcSubtract;

  /// Screen reader label of the + key.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get calcAdd;

  /// Calculator: use this amount.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get calcDone;

  /// Calculator error.
  ///
  /// In en, this message translates to:
  /// **'You cannot divide by zero.'**
  String get calcDivideByZero;

  /// Calculator error.
  ///
  /// In en, this message translates to:
  /// **'The total must be more than zero.'**
  String get calcNotPositive;

  /// Calculator error.
  ///
  /// In en, this message translates to:
  /// **'The total cannot be more than {amount}.'**
  String calcAboveMax(String amount);

  /// Date picker title, one day.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get datePickTitle;

  /// Date picker title, a range.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get dateRangeTitle;

  /// Date picker arrow.
  ///
  /// In en, this message translates to:
  /// **'Month before'**
  String get datePrevMonth;

  /// Date picker arrow.
  ///
  /// In en, this message translates to:
  /// **'Month after'**
  String get dateNextMonth;

  /// Date picker arrow.
  ///
  /// In en, this message translates to:
  /// **'Year before'**
  String get datePrevYear;

  /// Date picker arrow.
  ///
  /// In en, this message translates to:
  /// **'Year after'**
  String get dateNextYear;

  /// Date picker title button.
  ///
  /// In en, this message translates to:
  /// **'Choose month and year'**
  String get dateChooseMonth;

  /// Date picker title button while months show.
  ///
  /// In en, this message translates to:
  /// **'Back to the days'**
  String get dateBackToDays;

  /// Date picker close button.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get dateClose;

  /// Date picker: use this date.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get dateDone;

  /// A date range.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String dateSpan(String from, String to);

  /// A date range whose end is not chosen yet.
  ///
  /// In en, this message translates to:
  /// **'{from} to …'**
  String dateSpanOpen(String from);

  /// Date range preset.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get dateLast7;

  /// Date range preset.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get dateThisMonth;

  /// Date range preset.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get dateLastMonth;

  /// Screen reader label of a marked day.
  ///
  /// In en, this message translates to:
  /// **'{day}, {label}'**
  String dateMarked(String day, String label);

  /// Screen reader value of a chart point, column or day.
  ///
  /// In en, this message translates to:
  /// **'{label}, {value}'**
  String chartPoint(String label, String value);

  /// Screen reader value of a progress meter.
  ///
  /// In en, this message translates to:
  /// **'{percent} percent'**
  String meterPercent(int percent);

  /// No description provided for @controlOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get controlOn;

  /// No description provided for @controlOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get controlOff;

  /// No description provided for @searchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get searchClear;

  /// No description provided for @stepNumeralOf.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String stepNumeralOf(int total);

  /// No description provided for @stepNumeralLabel.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepNumeralLabel(int step, int total);

  /// No description provided for @insightsOpenCalendar.
  ///
  /// In en, this message translates to:
  /// **'Open the calendar'**
  String get insightsOpenCalendar;

  /// No description provided for @insightsWaveLabel.
  ///
  /// In en, this message translates to:
  /// **'Spending in {month}, day by day'**
  String insightsWaveLabel(String month);

  /// No description provided for @insightsWaveDay.
  ///
  /// In en, this message translates to:
  /// **'{date}, {amount}'**
  String insightsWaveDay(String date, String amount);

  /// No description provided for @insightsWaveToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get insightsWaveToday;

  /// No description provided for @insightsWaveDaySee.
  ///
  /// In en, this message translates to:
  /// **'See that day'**
  String get insightsWaveDaySee;

  /// No description provided for @insightsLookCloser.
  ///
  /// In en, this message translates to:
  /// **'Look closer'**
  String get insightsLookCloser;

  /// No description provided for @insightsSaveToKeep.
  ///
  /// In en, this message translates to:
  /// **'a month to keep'**
  String get insightsSaveToKeep;

  /// No description provided for @insightsSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change} other{{count} changes}}'**
  String insightsSaveChanges(int count);

  /// No description provided for @insightsCompareLess.
  ///
  /// In en, this message translates to:
  /// **'less than {month}'**
  String insightsCompareLess(String month);

  /// No description provided for @insightsCompareMore.
  ///
  /// In en, this message translates to:
  /// **'more than {month}'**
  String insightsCompareMore(String month);

  /// No description provided for @insightsCompareSameAs.
  ///
  /// In en, this message translates to:
  /// **'the same as {month}'**
  String insightsCompareSameAs(String month);

  /// No description provided for @insightsHabitsTopDay.
  ///
  /// In en, this message translates to:
  /// **'cost the most'**
  String get insightsHabitsTopDay;

  /// No description provided for @insightsTrendsUsual.
  ///
  /// In en, this message translates to:
  /// **'a usual month'**
  String get insightsTrendsUsual;

  /// No description provided for @insightsTrendsSoon.
  ///
  /// In en, this message translates to:
  /// **'Your months fill in here'**
  String get insightsTrendsSoon;

  /// No description provided for @insightsTrendsPremium.
  ///
  /// In en, this message translates to:
  /// **'A year of spending, on Premium'**
  String get insightsTrendsPremium;

  /// No description provided for @insightsWhereItWent.
  ///
  /// In en, this message translates to:
  /// **'Where it went'**
  String get insightsWhereItWent;

  /// No description provided for @insightsChangeOn.
  ///
  /// In en, this message translates to:
  /// **'{change} on {month}'**
  String insightsChangeOn(String change, String month);

  /// No description provided for @insightsSameAs.
  ///
  /// In en, this message translates to:
  /// **'same as {month}'**
  String insightsSameAs(String month);

  /// No description provided for @insightsAllPayments.
  ///
  /// In en, this message translates to:
  /// **'All payments'**
  String get insightsAllPayments;

  /// No description provided for @insightsAlso.
  ///
  /// In en, this message translates to:
  /// **'Also'**
  String get insightsAlso;

  /// No description provided for @insightsPatternsRow.
  ///
  /// In en, this message translates to:
  /// **'Patterns'**
  String get insightsPatternsRow;

  /// No description provided for @insightsPatternsNeedOk.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 needs your OK} other{{count} need your OK}}'**
  String insightsPatternsNeedOk(int count);

  /// No description provided for @insightsPatternsSub.
  ///
  /// In en, this message translates to:
  /// **'Habits Fincy noticed'**
  String get insightsPatternsSub;

  /// No description provided for @insightsYearSub.
  ///
  /// In en, this message translates to:
  /// **'Days under budget, month by month'**
  String get insightsYearSub;

  /// No description provided for @insightsMilestonesSub.
  ///
  /// In en, this message translates to:
  /// **'What you have reached'**
  String get insightsMilestonesSub;

  /// No description provided for @insightsStillWithYou.
  ///
  /// In en, this message translates to:
  /// **'Still with you'**
  String get insightsStillWithYou;

  /// No description provided for @insightsOverIncome.
  ///
  /// In en, this message translates to:
  /// **'Spent over what came in'**
  String get insightsOverIncome;

  /// No description provided for @insightsKept.
  ///
  /// In en, this message translates to:
  /// **'You kept {percent}% of the {amount} that came in in {month}.'**
  String insightsKept(int percent, String amount, String month);

  /// No description provided for @insightsOverIncomeBody.
  ///
  /// In en, this message translates to:
  /// **'{amount} came in in {month}.'**
  String insightsOverIncomeBody(String amount, String month);

  /// No description provided for @insightsCameIn.
  ///
  /// In en, this message translates to:
  /// **'Came in'**
  String get insightsCameIn;

  /// No description provided for @insightsWentOut.
  ///
  /// In en, this message translates to:
  /// **'Went out'**
  String get insightsWentOut;

  /// No description provided for @insightsByCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get insightsByCategory;

  /// No description provided for @insightsSpentRow.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get insightsSpentRow;

  /// No description provided for @insightsSaveMonthly.
  ///
  /// In en, this message translates to:
  /// **'{amount} a month'**
  String insightsSaveMonthly(String amount);

  /// No description provided for @insightsSourceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}}'**
  String insightsSourceCount(int count);

  /// No description provided for @insightsOtherSources.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get insightsOtherSources;

  /// No description provided for @categoryPagePlaces.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get categoryPagePlaces;

  /// No description provided for @categoryPagePlaceMeta.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments · about {amount} each}}'**
  String categoryPagePlaceMeta(int count, String amount);

  /// No description provided for @categoryPagePayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get categoryPagePayments;

  /// No description provided for @categoryPageAll.
  ///
  /// In en, this message translates to:
  /// **'All {count}'**
  String categoryPageAll(int count);

  /// No description provided for @categoryPageSubcategories.
  ///
  /// In en, this message translates to:
  /// **'By kind'**
  String get categoryPageSubcategories;

  /// No description provided for @categoryPageBudget.
  ///
  /// In en, this message translates to:
  /// **'{category} budget'**
  String categoryPageBudget(String category);

  /// No description provided for @categoryPageBudgetLeft.
  ///
  /// In en, this message translates to:
  /// **'{left} left of {limit}'**
  String categoryPageBudgetLeft(String left, String limit);

  /// No description provided for @categoryPageBudgetOver.
  ///
  /// In en, this message translates to:
  /// **'{over} over {limit}'**
  String categoryPageBudgetOver(String over, String limit);

  /// No description provided for @categoryPageEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here this month'**
  String get categoryPageEmptyTitle;

  /// No description provided for @categoryPageEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No spending of this kind in this month yet.'**
  String get categoryPageEmptyMessage;

  /// No description provided for @insightsWeekdayPlural.
  ///
  /// In en, this message translates to:
  /// **'{weekday}s'**
  String insightsWeekdayPlural(String weekday);

  /// No description provided for @insightsPremiumTag.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get insightsPremiumTag;

  /// No description provided for @insightsPageErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Insights did not load'**
  String get insightsPageErrorTitle;

  /// No description provided for @insightsPageErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Your payments are fine. This page is not.'**
  String get insightsPageErrorMessage;

  /// No description provided for @insightsChangeVs.
  ///
  /// In en, this message translates to:
  /// **'{change} vs same days of {month}'**
  String insightsChangeVs(String change, String month);

  /// No description provided for @comparePeriodTitle.
  ///
  /// In en, this message translates to:
  /// **'Compare with'**
  String get comparePeriodTitle;

  /// No description provided for @comparePeriodMonthSub.
  ///
  /// In en, this message translates to:
  /// **'{now} against {then}'**
  String comparePeriodMonthSub(String now, String then);

  /// No description provided for @comparePeriodFullSub.
  ///
  /// In en, this message translates to:
  /// **'So far against all of {month}'**
  String comparePeriodFullSub(String month);

  /// No description provided for @comparePeriodAverageSub.
  ///
  /// In en, this message translates to:
  /// **'Same days, {from} to {to}'**
  String comparePeriodAverageSub(String from, String to);

  /// No description provided for @comparePeriodCustomSub.
  ///
  /// In en, this message translates to:
  /// **'Pick the dates'**
  String get comparePeriodCustomSub;

  /// No description provided for @comparePremium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get comparePremium;

  /// No description provided for @compareLessNow.
  ///
  /// In en, this message translates to:
  /// **'{amount} less this period.'**
  String compareLessNow(String amount);

  /// No description provided for @compareMoreNow.
  ///
  /// In en, this message translates to:
  /// **'{amount} more this period.'**
  String compareMoreNow(String amount);

  /// No description provided for @compareSameNow.
  ///
  /// In en, this message translates to:
  /// **'The same as before.'**
  String get compareSameNow;

  /// No description provided for @compareChartLabel.
  ///
  /// In en, this message translates to:
  /// **'Spending so far, day by day, against the earlier period'**
  String get compareChartLabel;

  /// No description provided for @compareSeeDay.
  ///
  /// In en, this message translates to:
  /// **'See {day}'**
  String compareSeeDay(String day);

  /// No description provided for @compareNowBar.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get compareNowBar;

  /// No description provided for @compareThenBar.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get compareThenBar;

  /// Title of the detail page of money that came in.
  ///
  /// In en, this message translates to:
  /// **'Money received'**
  String get txnTitleReceived;

  /// Title of the detail page of a payment with no category.
  ///
  /// In en, this message translates to:
  /// **'Not sorted'**
  String get txnTitleUnsorted;

  /// Switch on the payment page: off leaves the payment out of every total.
  ///
  /// In en, this message translates to:
  /// **'Count in totals'**
  String get txnCountInTotals;

  /// Beside the category of received money.
  ///
  /// In en, this message translates to:
  /// **'Counts as income'**
  String get txnCountsAsIncome;

  /// Question on the card of a payment with no category.
  ///
  /// In en, this message translates to:
  /// **'What was {amount} for?'**
  String txnUnsortedTitle(String amount);

  /// Under the question: when the payment was made and from which account.
  ///
  /// In en, this message translates to:
  /// **'{when}, from {account}.'**
  String txnUnsortedBody(String when, String account);

  /// Button on the card of a payment with no category.
  ///
  /// In en, this message translates to:
  /// **'Choose category'**
  String get txnChooseCategory;

  /// On the page of a self-transfer or a card bill.
  ///
  /// In en, this message translates to:
  /// **'Your own money moving. It is not in your spending.'**
  String get txnOwnMoney;

  /// Button: the transfer was a real payment after all.
  ///
  /// In en, this message translates to:
  /// **'Count it as spending'**
  String get txnCountAsSpending;

  /// Row on the page of a hand-added entry with no note.
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get txnAddNote;

  /// Short button beside Split this that shows the bank message.
  ///
  /// In en, this message translates to:
  /// **'Original SMS'**
  String get txnOriginalSms;

  /// Heading over the other money received that month.
  ///
  /// In en, this message translates to:
  /// **'Received in {month}'**
  String txnMonthReceived(String month);

  /// Biggest saving
  ///
  /// In en, this message translates to:
  /// **'Biggest saving'**
  String get saveBiggest;

  /// Set a budget
  ///
  /// In en, this message translates to:
  /// **'Set a budget'**
  String get saveSetBudget;

  /// Also worth it
  ///
  /// In en, this message translates to:
  /// **'Also worth it'**
  String get saveAlsoWorth;

  /// {amount} a month
  ///
  /// In en, this message translates to:
  /// **'{amount} a month'**
  String saveAlsoTotal(String amount);

  /// Premium opens every tip and the payments behind it.
  ///
  /// In en, this message translates to:
  /// **'Premium opens every tip and the payments behind it.'**
  String get saveLockedBenefit;

  /// Title of the category sheet of received money.
  ///
  /// In en, this message translates to:
  /// **'What was this money?'**
  String get catSheetIncomeTitle;

  /// Label over the income categories.
  ///
  /// In en, this message translates to:
  /// **'Counts as income'**
  String get catSheetCountsAsIncome;

  /// Switch: use the picked category for every payment to this payee.
  ///
  /// In en, this message translates to:
  /// **'Remember for {payee}'**
  String catSheetRemember(String payee);

  /// Beside Fincy’s guessed category: takes the guess.
  ///
  /// In en, this message translates to:
  /// **'Use it'**
  String get catSheetUseIt;

  /// Morning
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get habitsPartMorning;

  /// Noon
  ///
  /// In en, this message translates to:
  /// **'Noon'**
  String get habitsPartNoon;

  /// Evening
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get habitsPartEvening;

  /// Night
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get habitsPartNight;

  /// All
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get habitsAll;

  /// Last 3 months. Outlined: your peak.
  ///
  /// In en, this message translates to:
  /// **'Last 3 months. Outlined: your peak.'**
  String get habitsOutlined;

  /// {day}, {part}: {amount}
  ///
  /// In en, this message translates to:
  /// **'{day}, {part}: {amount}'**
  String habitsCellSemantics(String day, String part, String amount);

  /// {from}–{to}
  ///
  /// In en, this message translates to:
  /// **'{from}–{to}'**
  String habitsWeekDays(int from, int to);

  /// {percent}%
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String habitsWeekShare(int percent);

  /// Facts
  ///
  /// In en, this message translates to:
  /// **'Facts'**
  String get habitsFacts;

  /// Patterns to confirm
  ///
  /// In en, this message translates to:
  /// **'Patterns to confirm'**
  String get habitsPatternsRow;

  /// If yes, new ones sort themselves as {category}.
  ///
  /// In en, this message translates to:
  /// **'If yes, new ones sort themselves as {category}.'**
  String patternIfYes(String category);

  /// Days
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get patternReadDays;

  /// {count, plural, one{See {count} payment} other{See all {count} payments}}
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{See {count} payment} other{See all {count} payments}}'**
  String patternSeeAll(int count);

  /// Change category
  ///
  /// In en, this message translates to:
  /// **'Change category'**
  String get patternChangeCategory;

  /// Button that saves a new or edited category.
  ///
  /// In en, this message translates to:
  /// **'Save category'**
  String get categorySaveAction;

  /// Hint in the empty category name field.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} characters'**
  String categoryNameHint(int max);

  /// Spent in {month} so far
  ///
  /// In en, this message translates to:
  /// **'Spent in {month} so far'**
  String trendsSpentSoFar(String month);

  /// Spent in {month}
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}'**
  String trendsSpentIn(String month);

  /// {amount} below a usual month.
  ///
  /// In en, this message translates to:
  /// **'{amount} below a usual month.'**
  String trendsBelowUsual(String amount);

  /// {amount} above a usual month.
  ///
  /// In en, this message translates to:
  /// **'{amount} above a usual month.'**
  String trendsAboveUsual(String amount);

  /// The same as a usual month.
  ///
  /// In en, this message translates to:
  /// **'The same as a usual month.'**
  String get trendsAtUsual;

  /// Open {month}
  ///
  /// In en, this message translates to:
  /// **'Open {month}'**
  String trendsOpenMonth(String month);

  /// {days, plural, =0{today} =1{in 1 day} other{in {days} days}}
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{today} =1{in 1 day} other{in {days} days}}'**
  String recurringInDays(int days);

  /// Spent in the last {count} months
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Spent this month} other{Spent in the last {count} months}}'**
  String yearSpentIn(int count);

  /// Spending month by month
  ///
  /// In en, this message translates to:
  /// **'Spending month by month'**
  String get yearColumnsLabel;

  /// {amount} above a usual month of {usual}.
  ///
  /// In en, this message translates to:
  /// **'{amount} above a usual month of {usual}.'**
  String yearAboveUsual(String amount, String usual);

  /// {amount} below a usual month of {usual}.
  ///
  /// In en, this message translates to:
  /// **'{amount} below a usual month of {usual}.'**
  String yearBelowUsual(String amount, String usual);

  /// Calm days
  ///
  /// In en, this message translates to:
  /// **'Calm days'**
  String get yearCalmDays;

  /// days under budget
  ///
  /// In en, this message translates to:
  /// **'days under budget'**
  String get yearCalmHint;

  /// {month}: {calm} of {days} days were calm.
  ///
  /// In en, this message translates to:
  /// **'{month}: {calm} of {days} days were calm.'**
  String yearCalmMonth(String month, int calm, int days);

  /// Lowest spend
  ///
  /// In en, this message translates to:
  /// **'Lowest spend'**
  String get yearLowestLabel;

  /// Open trends
  ///
  /// In en, this message translates to:
  /// **'Open trends'**
  String get yearOpenTrends;

  /// Reached
  ///
  /// In en, this message translates to:
  /// **'Reached'**
  String get milestoneReached;

  /// See your rules
  ///
  /// In en, this message translates to:
  /// **'See your rules'**
  String get milestoneSeeRules;

  /// Next
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get milestoneNext;

  /// {count} to go
  ///
  /// In en, this message translates to:
  /// **'{count} to go'**
  String milestoneToGo(int count);

  /// of {target}
  ///
  /// In en, this message translates to:
  /// **'of {target}'**
  String milestoneOfTarget(int target);

  /// By category
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get trendsByCategory;

  /// {percent} on usual
  ///
  /// In en, this message translates to:
  /// **'{percent} on usual'**
  String trendsOnUsual(String percent);

  /// Dashed line: a usual month.
  ///
  /// In en, this message translates to:
  /// **'Dashed line: a usual month.'**
  String get trendsUsualNote;

  /// Button and sheet title for the filters of the list.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get transactionsFilter;

  /// Label over All, Spent, Received in the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get transactionsFilterMoney;

  /// Label over the category chips in the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get transactionsFilterCategory;

  /// Chip and button that opens the date range picker.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get transactionsPickDates;

  /// Switch in the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'Only unsure payments'**
  String get transactionsOnlyUnsure;

  /// Button that closes the filter sheet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 payment} other{Show {count} payments}}'**
  String transactionsShowPayments(int count);

  /// Label over the count of payments on the month card.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get transactionsPayments;

  /// Label of the month card.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}'**
  String transactionsSpentIn(String month);

  /// Label of the month card on the Received tab.
  ///
  /// In en, this message translates to:
  /// **'Received in {month}'**
  String transactionsReceivedIn(String month);

  /// Heading over payments that nearly match the filters.
  ///
  /// In en, this message translates to:
  /// **'Almost matched'**
  String get transactionsAlmost;

  /// Nothing matches Received but Spent payments do.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Nothing received, but 1 paid} other{Nothing received, but {count} paid}}'**
  String transactionsNearReceived(int count);

  /// Nothing matches Spent but received payments do.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Nothing spent, but 1 received} other{Nothing spent, but {count} received}}'**
  String transactionsNearSpent(int count);

  /// Button that shows the near matches.
  ///
  /// In en, this message translates to:
  /// **'Show those'**
  String get transactionsShowThose;

  /// Search hint where no category can be created.
  ///
  /// In en, this message translates to:
  /// **'Search categories'**
  String get categorySearchOnly;

  /// Chip that dates the entry yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get addYesterday;

  /// Chip that opens the date picker.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get addPickDate;

  /// The line on the amount card that opens the name and note.
  ///
  /// In en, this message translates to:
  /// **'What was it, or a note'**
  String get addWhat;

  /// The line on the received-money card that opens the name and note.
  ///
  /// In en, this message translates to:
  /// **'Who from, or a note'**
  String get addWhoFrom;

  /// No description provided for @askTitle.
  ///
  /// In en, this message translates to:
  /// **'{amount} for {category}?'**
  String askTitle(String amount, String category);

  /// No description provided for @askTitleNoGuess.
  ///
  /// In en, this message translates to:
  /// **'{amount}, what was it?'**
  String askTitleNoGuess(String amount);

  /// No description provided for @askYesCategory.
  ///
  /// In en, this message translates to:
  /// **'Yes, {category}'**
  String askYesCategory(String category);

  /// No description provided for @askPayments.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 payment} other{{n} payments}}'**
  String askPayments(int n);

  /// No description provided for @askToAnswer.
  ///
  /// In en, this message translates to:
  /// **'{n} to answer'**
  String askToAnswer(int n);

  /// No description provided for @askLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'{n} payments with {name}'**
  String askLinkTitle(int n, String name);

  /// No description provided for @askLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Count these as one? {net}.'**
  String askLinkBody(String net);

  /// No description provided for @askCountAsOne.
  ///
  /// In en, this message translates to:
  /// **'Count as one'**
  String get askCountAsOne;

  /// No description provided for @askKeepApart.
  ///
  /// In en, this message translates to:
  /// **'Keep apart'**
  String get askKeepApart;

  /// No description provided for @askSeeLinked.
  ///
  /// In en, this message translates to:
  /// **'See them'**
  String get askSeeLinked;

  /// No description provided for @askSeeAllLinked.
  ///
  /// In en, this message translates to:
  /// **'All linked'**
  String get askSeeAllLinked;

  /// No description provided for @askGapReceived.
  ///
  /// In en, this message translates to:
  /// **'{amount} came in without a message'**
  String askGapReceived(String amount);

  /// No description provided for @askGapSpent.
  ///
  /// In en, this message translates to:
  /// **'{amount} went out without a message'**
  String askGapSpent(String amount);

  /// No description provided for @askGapAccount.
  ///
  /// In en, this message translates to:
  /// **'{bank} ••{account}'**
  String askGapAccount(String bank, String account);

  /// No description provided for @homeWaveSpent.
  ///
  /// In en, this message translates to:
  /// **'Spending by day in {month}'**
  String homeWaveSpent(String month);

  /// No description provided for @homeWaveReceived.
  ///
  /// In en, this message translates to:
  /// **'Money received by day in {month}'**
  String homeWaveReceived(String month);

  /// No description provided for @homeDayValue.
  ///
  /// In en, this message translates to:
  /// **'{date}, {amount}'**
  String homeDayValue(String date, String amount);

  /// No description provided for @homeDayPayments.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{No payments on {date}} =1{1 payment on {date}} other{{n} payments on {date}}}'**
  String homeDayPayments(int n, String date);

  /// No description provided for @homeWholeMonth.
  ///
  /// In en, this message translates to:
  /// **'Whole month'**
  String get homeWholeMonth;

  /// No description provided for @homeAllPayments.
  ///
  /// In en, this message translates to:
  /// **'All payments'**
  String get homeAllPayments;

  /// No description provided for @homeOwedLabel.
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get homeOwedLabel;

  /// No description provided for @homeReadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading your messages'**
  String get homeReadingTitle;

  /// No description provided for @homeReadingCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 message read} other{{n} messages read}}'**
  String homeReadingCount(int n);

  /// No description provided for @homeReadingWords.
  ///
  /// In en, this message translates to:
  /// **'Totals appear when Fincy has read them all.'**
  String get homeReadingWords;

  /// No description provided for @homeReadingFoot.
  ///
  /// In en, this message translates to:
  /// **'Messages are read on this phone. Their text never leaves it.'**
  String get homeReadingFoot;

  /// No description provided for @homeErrorBank.
  ///
  /// In en, this message translates to:
  /// **'Bank messages'**
  String get homeErrorBank;

  /// No description provided for @homeErrorUntouched.
  ///
  /// In en, this message translates to:
  /// **'Untouched'**
  String get homeErrorUntouched;

  /// No description provided for @homeErrorSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved payments'**
  String get homeErrorSaved;

  /// No description provided for @homeErrorNotLoading.
  ///
  /// In en, this message translates to:
  /// **'Not loading'**
  String get homeErrorNotLoading;

  /// No description provided for @homeErrorTotals.
  ///
  /// In en, this message translates to:
  /// **'{month} totals'**
  String homeErrorTotals(String month);

  /// No description provided for @homeErrorHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden for now'**
  String get homeErrorHidden;

  /// No description provided for @homeErrorHelp.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get homeErrorHelp;

  /// No description provided for @homeImportStatement.
  ///
  /// In en, this message translates to:
  /// **'Import a statement'**
  String get homeImportStatement;

  /// No description provided for @chooserSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Add or split'**
  String get chooserSheetTitle;

  /// No description provided for @chooserSplitBill.
  ///
  /// In en, this message translates to:
  /// **'Split a bill'**
  String get chooserSplitBill;

  /// No description provided for @chooserSplitBody.
  ///
  /// In en, this message translates to:
  /// **'Share a payment with people.'**
  String get chooserSplitBody;

  /// No description provided for @chooserAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Add a payment'**
  String get chooserAddPayment;

  /// No description provided for @chooserAddReceived.
  ///
  /// In en, this message translates to:
  /// **'Add money received'**
  String get chooserAddReceived;

  /// No description provided for @inboxEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get inboxEarlier;

  /// No description provided for @inboxNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get inboxNew;

  /// No description provided for @inboxClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear the inbox?'**
  String get inboxClearTitle;

  /// No description provided for @inboxClearMessage.
  ///
  /// In en, this message translates to:
  /// **'Your payments stay. Only these notices go.'**
  String get inboxClearMessage;

  /// No description provided for @inboxClearCancel.
  ///
  /// In en, this message translates to:
  /// **'Keep them'**
  String get inboxClearCancel;

  /// No description provided for @inboxArrives.
  ///
  /// In en, this message translates to:
  /// **'These show up here when they happen.'**
  String get inboxArrives;

  /// No description provided for @inboxArrivesPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get inboxArrivesPayments;

  /// No description provided for @inboxArrivesPaymentsWhen.
  ///
  /// In en, this message translates to:
  /// **'As you pay'**
  String get inboxArrivesPaymentsWhen;

  /// No description provided for @inboxArrivesPatterns.
  ///
  /// In en, this message translates to:
  /// **'Patterns'**
  String get inboxArrivesPatterns;

  /// No description provided for @inboxArrivesPatternsWhen.
  ///
  /// In en, this message translates to:
  /// **'A new routine'**
  String get inboxArrivesPatternsWhen;

  /// No description provided for @calendarCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare with {month}'**
  String calendarCompare(String month);

  /// No description provided for @calendarDaySheet.
  ///
  /// In en, this message translates to:
  /// **'One day'**
  String get calendarDaySheet;

  /// No description provided for @calendarDayBefore.
  ///
  /// In en, this message translates to:
  /// **'Day before'**
  String get calendarDayBefore;

  /// No description provided for @calendarDayAfter.
  ///
  /// In en, this message translates to:
  /// **'Day after'**
  String get calendarDayAfter;

  /// No description provided for @justPaidOpenCount.
  ///
  /// In en, this message translates to:
  /// **'{n} left'**
  String justPaidOpenCount(int n);

  /// No description provided for @todayReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get todayReview;

  /// No description provided for @todayLess.
  ///
  /// In en, this message translates to:
  /// **'{amount} less than a usual day'**
  String todayLess(String amount);

  /// No description provided for @todayMore.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than a usual day'**
  String todayMore(String amount);

  /// No description provided for @todaySameAsUsual.
  ///
  /// In en, this message translates to:
  /// **'The same as a usual day'**
  String get todaySameAsUsual;

  /// No description provided for @todayBar.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayBar;

  /// No description provided for @todayUsualBar.
  ///
  /// In en, this message translates to:
  /// **'Usual'**
  String get todayUsualBar;

  /// No description provided for @todayConfirmed.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 payment confirmed.} other{{n} payments confirmed.}}'**
  String todayConfirmed(int n);

  /// No description provided for @todayDealt.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 payment dealt with today.} other{{n} payments dealt with today.}} New payments show up here.'**
  String todayDealt(int n);

  /// No description provided for @todayTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get todayTotal;

  /// No description provided for @todayUsualDay.
  ///
  /// In en, this message translates to:
  /// **'A usual day'**
  String get todayUsualDay;

  /// No description provided for @balanceAskReceived.
  ///
  /// In en, this message translates to:
  /// **'Did you receive this?'**
  String get balanceAskReceived;

  /// No description provided for @balanceAskSpent.
  ///
  /// In en, this message translates to:
  /// **'Did you spend this?'**
  String get balanceAskSpent;

  /// No description provided for @balanceAddAmount.
  ///
  /// In en, this message translates to:
  /// **'Add {amount}'**
  String balanceAddAmount(String amount);

  /// No description provided for @balanceEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get balanceEdit;

  /// No description provided for @balanceEditLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit the amount'**
  String get balanceEditLabel;

  /// No description provided for @linkedCountedAsOne.
  ///
  /// In en, this message translates to:
  /// **'Counted as one'**
  String get linkedCountedAsOne;

  /// No description provided for @linkedKeptApart.
  ///
  /// In en, this message translates to:
  /// **'Kept apart'**
  String get linkedKeptApart;

  /// Words under the file outline on the statement import screen.
  ///
  /// In en, this message translates to:
  /// **'Your statement'**
  String get statementYourStatement;

  /// Line under Your statement.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose a PDF'**
  String get statementTapToChoose;

  /// What happens to the picked file.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads it on this phone. The file and its text are not kept or sent anywhere.'**
  String get statementPrivacy;

  /// Headline of the statement preview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to add} =1{Fincy missed 1 payment} other{Fincy missed {count} payments}}'**
  String statementMissed(int count);

  /// How many statement rows Fincy already has.
  ///
  /// In en, this message translates to:
  /// **'{count} already in Fincy'**
  String statementAlready(int count);

  /// Opens the bank and account chooser.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get statementChange;

  /// Button that applies the chosen bank.
  ///
  /// In en, this message translates to:
  /// **'Use {bank}'**
  String statementUseBank(String bank);

  /// Button when the statement has nothing new.
  ///
  /// In en, this message translates to:
  /// **'See payments'**
  String get statementSeePayments;

  /// No description provided for @askSeeInvites.
  ///
  /// In en, this message translates to:
  /// **'See invites'**
  String get askSeeInvites;

  /// No description provided for @homeTabSpent.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get homeTabSpent;

  /// No description provided for @homeTabReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get homeTabReceived;

  /// No description provided for @homeAddByHand.
  ///
  /// In en, this message translates to:
  /// **'Add by hand'**
  String get homeAddByHand;

  /// No description provided for @splitsOverallGet.
  ///
  /// In en, this message translates to:
  /// **'Overall you get back'**
  String get splitsOverallGet;

  /// No description provided for @splitsOverallOwe.
  ///
  /// In en, this message translates to:
  /// **'Overall you owe'**
  String get splitsOverallOwe;

  /// No description provided for @splitsComingGoing.
  ///
  /// In en, this message translates to:
  /// **'{owed} coming in, {owe} going out'**
  String splitsComingGoing(String owed, String owe);

  /// No description provided for @splitsToCollect.
  ///
  /// In en, this message translates to:
  /// **'To collect'**
  String get splitsToCollect;

  /// No description provided for @splitsToPay.
  ///
  /// In en, this message translates to:
  /// **'To pay'**
  String get splitsToPay;

  /// No description provided for @splitsEveryoneElse.
  ///
  /// In en, this message translates to:
  /// **'Everyone else'**
  String get splitsEveryoneElse;

  /// No description provided for @splitsInvitesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 invite is waiting} other{{count} invites are waiting}}'**
  String splitsInvitesWaiting(int count);

  /// No description provided for @invitesTitle.
  ///
  /// In en, this message translates to:
  /// **'Invites'**
  String get invitesTitle;

  /// No description provided for @invitesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No invites'**
  String get invitesEmptyTitle;

  /// No description provided for @invitesEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Invites from your friends show here.'**
  String get invitesEmptyMessage;

  /// No description provided for @invitesJoin.
  ///
  /// In en, this message translates to:
  /// **'Join {group}'**
  String invitesJoin(String group);

  /// No description provided for @invitesSplitWithMe.
  ///
  /// In en, this message translates to:
  /// **'Split with me'**
  String get invitesSplitWithMe;

  /// No description provided for @invitesByline.
  ///
  /// In en, this message translates to:
  /// **'{name} · {date}'**
  String invitesByline(String name, String date);

  /// No description provided for @splitsBalancesButton.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get splitsBalancesButton;

  /// No description provided for @splitsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Title, person or amount'**
  String get splitsSearchHint;

  /// No description provided for @splitsWhoPaid.
  ///
  /// In en, this message translates to:
  /// **'Who paid'**
  String get splitsWhoPaid;

  /// No description provided for @splitsWhoPaidNamed.
  ///
  /// In en, this message translates to:
  /// **'{name} paid'**
  String splitsWhoPaidNamed(String name);

  /// No description provided for @splitsAnyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone'**
  String get splitsAnyone;

  /// No description provided for @splitsDateChip.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get splitsDateChip;

  /// No description provided for @splitsAnyDate.
  ///
  /// In en, this message translates to:
  /// **'Any date'**
  String get splitsAnyDate;

  /// No description provided for @splitsDayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get splitsDayToday;

  /// No description provided for @splitsDayYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get splitsDayYesterday;

  /// No description provided for @splitsPickDates.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get splitsPickDates;

  /// No description provided for @splitsUnsettled.
  ///
  /// In en, this message translates to:
  /// **'Unsettled'**
  String get splitsUnsettled;

  /// No description provided for @splitsClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get splitsClearFilters;

  /// No description provided for @splitsNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get splitsNoMatches;

  /// No description provided for @splitsNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'Try another search or clear the filters.'**
  String get splitsNoMatchesBody;

  /// No description provided for @splitsNothingUnsettled.
  ///
  /// In en, this message translates to:
  /// **'Nothing is unsettled in this group.'**
  String get splitsNothingUnsettled;

  /// No description provided for @splitsSearchOlder.
  ///
  /// In en, this message translates to:
  /// **'Search older splits'**
  String get splitsSearchOlder;

  /// No description provided for @splitsEveryoneSettled.
  ///
  /// In en, this message translates to:
  /// **'Everyone is settled up'**
  String get splitsEveryoneSettled;

  /// No description provided for @splitsEmptySplitSub.
  ///
  /// In en, this message translates to:
  /// **'From a payment, or type an amount'**
  String get splitsEmptySplitSub;

  /// No description provided for @splitsEmptyGroupSub.
  ///
  /// In en, this message translates to:
  /// **'Trips, flats, anything you share'**
  String get splitsEmptyGroupSub;

  /// No description provided for @splitsEmptyInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get splitsEmptyInviteTitle;

  /// No description provided for @splitsEmptyInviteSub.
  ///
  /// In en, this message translates to:
  /// **'You both get 30 days of Premium'**
  String get splitsEmptyInviteSub;

  /// No description provided for @splitsAnotherColour.
  ///
  /// In en, this message translates to:
  /// **'Another colour'**
  String get splitsAnotherColour;

  /// No description provided for @addPersonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addPersonAdd;

  /// No description provided for @inviteEmailSub.
  ///
  /// In en, this message translates to:
  /// **'Choose an address'**
  String get inviteEmailSub;

  /// No description provided for @inviteMoreSub.
  ///
  /// In en, this message translates to:
  /// **'Any app on this phone'**
  String get inviteMoreSub;

  /// No description provided for @balanceGapMessageWhy.
  ///
  /// In en, this message translates to:
  /// **'Your balance changed and no message said why.'**
  String get balanceGapMessageWhy;

  /// Takes a counted group apart.
  ///
  /// In en, this message translates to:
  /// **'Count separately'**
  String get linkedCountSeparately;

  /// Opens the sheet with the payments of a group.
  ///
  /// In en, this message translates to:
  /// **'Add or remove payments'**
  String get linkedAddOrRemove;

  /// Takes one payment out of a group.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get linkedRemove;

  /// Answer: these are separate payments.
  ///
  /// In en, this message translates to:
  /// **'Keep apart'**
  String get linkedKeepApart;

  /// Answer: count the ticked payments as one.
  ///
  /// In en, this message translates to:
  /// **'Count {count} as one'**
  String linkedCountAsOne(int count);

  /// Suggestions still to answer.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set left} other{{count} sets left}}'**
  String linkedSetsLeft(int count);

  /// Headline of the waiting card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set of payments looks like one} other{{count} sets of payments look like one}}'**
  String linkedSetsLookOne(int count);

  /// Under the waiting headline.
  ///
  /// In en, this message translates to:
  /// **'Your totals do not change until you say so.'**
  String get linkedTotalsWait;

  /// Opens the review of the suggestions.
  ///
  /// In en, this message translates to:
  /// **'Review them'**
  String get linkedReviewThem;

  /// Body of the empty linked page.
  ///
  /// In en, this message translates to:
  /// **'Fincy asks here when payments look like one.'**
  String get linkedAsksHere;

  /// Button of the empty linked page.
  ///
  /// In en, this message translates to:
  /// **'See all payments'**
  String get linkedSeeAllPayments;

  /// Swipe-right hint on the review card.
  ///
  /// In en, this message translates to:
  /// **'Count as one'**
  String get linkedCountAsOneHint;

  /// No description provided for @budgetsCanSpend.
  ///
  /// In en, this message translates to:
  /// **'You can spend'**
  String get budgetsCanSpend;

  /// No description provided for @budgetsPerDayUntil.
  ///
  /// In en, this message translates to:
  /// **'a day until {date} and stay inside your {limit}.'**
  String budgetsPerDayUntil(String date, String limit);

  /// No description provided for @budgetsOverBy.
  ///
  /// In en, this message translates to:
  /// **'You are over by'**
  String get budgetsOverBy;

  /// No description provided for @budgetsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 budget} other{{count} budgets}}'**
  String budgetsCount(int count);

  /// No description provided for @budgetsOverOf.
  ///
  /// In en, this message translates to:
  /// **'over the {limit} limit'**
  String budgetsOverOf(String limit);

  /// No description provided for @budgetsWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get budgetsWeek;

  /// No description provided for @budgetsFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get budgetsFinished;

  /// No description provided for @budgetsStartOne.
  ///
  /// In en, this message translates to:
  /// **'Or start with one category'**
  String get budgetsStartOne;

  /// No description provided for @budgetsSuggestedAll.
  ///
  /// In en, this message translates to:
  /// **'Suggested for everything'**
  String get budgetsSuggestedAll;

  /// No description provided for @budgetsSuggestMonthly.
  ///
  /// In en, this message translates to:
  /// **'a month. {basis}.'**
  String budgetsSuggestMonthly(String basis);

  /// No description provided for @budgetOpenHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the budget'**
  String get budgetOpenHint;

  /// No description provided for @budgetNamed.
  ///
  /// In en, this message translates to:
  /// **'{name} budget'**
  String budgetNamed(String name);

  /// No description provided for @budgetSaved.
  ///
  /// In en, this message translates to:
  /// **'Budget saved'**
  String get budgetSaved;

  /// No description provided for @budgetUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get budgetUndo;

  /// No description provided for @budgetKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get budgetKeep;

  /// No description provided for @budgetDetailOver.
  ///
  /// In en, this message translates to:
  /// **'over. {spent} spent of {limit}.'**
  String budgetDetailOver(String spent, String limit);

  /// No description provided for @budgetDetailLeft.
  ///
  /// In en, this message translates to:
  /// **'left. {spent} spent of {limit}.'**
  String budgetDetailLeft(String spent, String limit);

  /// No description provided for @budgetLimitLine.
  ///
  /// In en, this message translates to:
  /// **'Limit {limit}'**
  String budgetLimitLine(String limit);

  /// No description provided for @budgetToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get budgetToday;

  /// No description provided for @budgetTouchLine.
  ///
  /// In en, this message translates to:
  /// **'Touch the line to see a day'**
  String get budgetTouchLine;

  /// No description provided for @budgetDaySpent.
  ///
  /// In en, this message translates to:
  /// **'{amount} that day'**
  String budgetDaySpent(String amount);

  /// No description provided for @budgetDayNothing.
  ///
  /// In en, this message translates to:
  /// **'nothing that day'**
  String get budgetDayNothing;

  /// No description provided for @budgetPayments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}}'**
  String budgetPayments(int count);

  /// No description provided for @budgetAllDays.
  ///
  /// In en, this message translates to:
  /// **'All days'**
  String get budgetAllDays;

  /// No description provided for @budgetNoPaymentsDay.
  ///
  /// In en, this message translates to:
  /// **'No payments this day'**
  String get budgetNoPaymentsDay;

  /// No description provided for @budgetPace.
  ///
  /// In en, this message translates to:
  /// **'At this pace {period} ends near {amount}.'**
  String budgetPace(String period, String amount);

  /// No description provided for @budgetPaceWeek.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get budgetPaceWeek;

  /// No description provided for @budgetPaceDates.
  ///
  /// In en, this message translates to:
  /// **'the budget'**
  String get budgetPaceDates;

  /// No description provided for @budgetChangeLimit.
  ///
  /// In en, this message translates to:
  /// **'Change limit'**
  String get budgetChangeLimit;

  /// No description provided for @budgetStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String budgetStarts(String date);

  /// No description provided for @budgetOlderHidden.
  ///
  /// In en, this message translates to:
  /// **'Older payments are part of Premium.'**
  String get budgetOlderHidden;

  /// No description provided for @budgetGone.
  ///
  /// In en, this message translates to:
  /// **'This budget is gone'**
  String get budgetGone;

  /// No description provided for @budgetGoneMessage.
  ///
  /// In en, this message translates to:
  /// **'It may have been removed.'**
  String get budgetGoneMessage;

  /// No description provided for @budgetGoneAction.
  ///
  /// In en, this message translates to:
  /// **'See budgets'**
  String get budgetGoneAction;

  /// No description provided for @budgetUseSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Use {amount}, {months, plural, =1{from your last month} other{from your last {months} months}}'**
  String budgetUseSuggestion(String amount, int months);

  /// No description provided for @budgetCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get budgetCustom;

  /// No description provided for @budgetCustomTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom budget'**
  String get budgetCustomTitle;

  /// No description provided for @budgetName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get budgetName;

  /// No description provided for @budgetNameHint.
  ///
  /// In en, this message translates to:
  /// **'Eating out, Goa trip'**
  String get budgetNameHint;

  /// No description provided for @budgetCovers.
  ///
  /// In en, this message translates to:
  /// **'What it covers'**
  String get budgetCovers;

  /// No description provided for @budgetAddPayees.
  ///
  /// In en, this message translates to:
  /// **'Add payees'**
  String get budgetAddPayees;

  /// No description provided for @budgetAddPayeesSub.
  ///
  /// In en, this message translates to:
  /// **'Shops or people you pay'**
  String get budgetAddPayeesSub;

  /// No description provided for @budgetPayeesChosen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payee chosen} other{{count} payees chosen}}'**
  String budgetPayeesChosen(int count);

  /// No description provided for @budgetHowLong.
  ///
  /// In en, this message translates to:
  /// **'How long'**
  String get budgetHowLong;

  /// No description provided for @budgetWeekly.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get budgetWeekly;

  /// No description provided for @budgetMonthly.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get budgetMonthly;

  /// No description provided for @budgetDates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get budgetDates;

  /// No description provided for @budgetPickDates.
  ///
  /// In en, this message translates to:
  /// **'Pick the dates'**
  String get budgetPickDates;

  /// No description provided for @budgetDatesSpan.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String budgetDatesSpan(String from, String to);

  /// No description provided for @budgetSetAmount.
  ///
  /// In en, this message translates to:
  /// **'Set the amount'**
  String get budgetSetAmount;

  /// No description provided for @budgetNeedName.
  ///
  /// In en, this message translates to:
  /// **'Give the budget a name'**
  String get budgetNeedName;

  /// No description provided for @budgetNeedCover.
  ///
  /// In en, this message translates to:
  /// **'Choose a category or a payee'**
  String get budgetNeedCover;

  /// No description provided for @budgetNeedDates.
  ///
  /// In en, this message translates to:
  /// **'Choose the dates'**
  String get budgetNeedDates;

  /// No description provided for @budgetDatesTooLong.
  ///
  /// In en, this message translates to:
  /// **'Choose a shorter run of dates'**
  String get budgetDatesTooLong;

  /// No description provided for @budgetNeedChoice.
  ///
  /// In en, this message translates to:
  /// **'Choose what it applies to'**
  String get budgetNeedChoice;

  /// No description provided for @budgetAmountTitle.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get budgetAmountTitle;

  /// No description provided for @budgetEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get budgetEveryWeek;

  /// No description provided for @budgetEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get budgetEveryMonth;

  /// No description provided for @budgetAlreadySpent.
  ///
  /// In en, this message translates to:
  /// **'{amount} already spent on these'**
  String budgetAlreadySpent(String amount);

  /// No description provided for @budgetPayeeSearch.
  ///
  /// In en, this message translates to:
  /// **'Search payees'**
  String get budgetPayeeSearch;

  /// No description provided for @budgetChoosePayees.
  ///
  /// In en, this message translates to:
  /// **'Choose payees'**
  String get budgetChoosePayees;

  /// No description provided for @budgetNoPayee.
  ///
  /// In en, this message translates to:
  /// **'No payee called “{query}”'**
  String budgetNoPayee(String query);

  /// No description provided for @budgetNoPayeesYet.
  ///
  /// In en, this message translates to:
  /// **'No payments to pick a payee from yet'**
  String get budgetNoPayeesYet;

  /// No description provided for @budgetDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get budgetDone;

  /// No description provided for @budgetDoneCount.
  ///
  /// In en, this message translates to:
  /// **'Done, {count} chosen'**
  String budgetDoneCount(int count);

  /// No description provided for @budgetMeansLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left, about {perDay} a day'**
  String budgetMeansLeft(String amount, String perDay);

  /// No description provided for @budgetMeansLeftOnly.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String budgetMeansLeftOnly(String amount);

  /// No description provided for @budgetMeansOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} over already this month'**
  String budgetMeansOver(String amount);

  /// No description provided for @budgetMoreCategories.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get budgetMoreCategories;

  /// No description provided for @profileCardStats.
  ///
  /// In en, this message translates to:
  /// **'{months, plural, =1{1 month} other{{months} months}} tracked · {payments, plural, =1{1 payment} other{{payments} payments}}'**
  String profileCardStats(int months, int payments);

  /// No description provided for @profileCardSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {percent}% of last month\'s money in.'**
  String profileCardSaved(int percent);

  /// No description provided for @profileBanksNote.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{None seen yet} =1{1 account} other{{count} accounts}}'**
  String profileBanksNote(int count);

  /// No description provided for @profileRecurringNote.
  ///
  /// In en, this message translates to:
  /// **'What repeats'**
  String get profileRecurringNote;

  /// No description provided for @profileLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get profileLinked;

  /// No description provided for @profileLinkedNote.
  ///
  /// In en, this message translates to:
  /// **'Money that cancels'**
  String get profileLinkedNote;

  /// No description provided for @editProfilePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get editProfilePhone;

  /// No description provided for @editProfilePhoneNote.
  ///
  /// In en, this message translates to:
  /// **'You sign in with this number, so it cannot be changed here.'**
  String get editProfilePhoneNote;

  /// No description provided for @banksBalanceChecks.
  ///
  /// In en, this message translates to:
  /// **'Balance checks'**
  String get banksBalanceChecks;

  /// No description provided for @banksBalanceChecksSub.
  ///
  /// In en, this message translates to:
  /// **'Money that moved without a message'**
  String get banksBalanceChecksSub;

  /// No description provided for @banksSupportedRowSub.
  ///
  /// In en, this message translates to:
  /// **'What else Fincy can read'**
  String get banksSupportedRowSub;

  /// No description provided for @banksAddStatement.
  ///
  /// In en, this message translates to:
  /// **'Add a bank statement'**
  String get banksAddStatement;

  /// No description provided for @premiumBrand.
  ///
  /// In en, this message translates to:
  /// **'Fincy Premium'**
  String get premiumBrand;

  /// No description provided for @helpHero.
  ///
  /// In en, this message translates to:
  /// **'What do you need a hand with?'**
  String get helpHero;

  /// No description provided for @tabOrderOpensOn.
  ///
  /// In en, this message translates to:
  /// **'Fincy opens on'**
  String get tabOrderOpensOn;

  /// No description provided for @tabOrderMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move {tab} up'**
  String tabOrderMoveUp(String tab);

  /// No description provided for @tabOrderMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move {tab} down'**
  String tabOrderMoveDown(String tab);

  /// No description provided for @settingsLook.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get settingsLook;

  /// No description provided for @settingsAlertsAndSafety.
  ///
  /// In en, this message translates to:
  /// **'Alerts and safety'**
  String get settingsAlertsAndSafety;

  /// No description provided for @importCardTitle.
  ///
  /// In en, this message translates to:
  /// **'A payment missing?'**
  String get importCardTitle;

  /// No description provided for @paywallClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get paywallClose;

  /// No description provided for @bankSampleIntro.
  ///
  /// In en, this message translates to:
  /// **'You can add one message from the bank. Account numbers, card numbers and amounts are turned into zeros on this phone, before anything is sent.'**
  String get bankSampleIntro;

  /// No description provided for @bankSampleField.
  ///
  /// In en, this message translates to:
  /// **'One message from the bank'**
  String get bankSampleField;

  /// No description provided for @bankSamplePaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get bankSamplePaste;

  /// No description provided for @bankSamplePreview.
  ///
  /// In en, this message translates to:
  /// **'What will be sent'**
  String get bankSamplePreview;

  /// No description provided for @bankSampleEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet. Paste a message and it shows here with its numbers hidden.'**
  String get bankSampleEmpty;

  /// No description provided for @bankSampleRefused.
  ///
  /// In en, this message translates to:
  /// **'This message cannot be sent. Codes and login messages stay on your phone.'**
  String get bankSampleRefused;

  /// No description provided for @bankSampleInclude.
  ///
  /// In en, this message translates to:
  /// **'Send this masked message with my request'**
  String get bankSampleInclude;

  /// No description provided for @bankSampleNote.
  ///
  /// In en, this message translates to:
  /// **'Names and UPI IDs are hidden where Fincy can spot them. Read the preview before you send.'**
  String get bankSampleNote;

  /// Welcome text on iPhone, which has no SMS access.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads your bank emails and statements on this phone. It asks only when unsure, and splits bills with friends.'**
  String get welcomeBodyIos;

  /// Label over the sample figures on the welcome screen.
  ///
  /// In en, this message translates to:
  /// **'An example, not your money'**
  String get welcomeExample;

  /// Sample total on the welcome screen.
  ///
  /// In en, this message translates to:
  /// **'Spent this month'**
  String get welcomeExampleTotal;

  /// Sample amount.
  ///
  /// In en, this message translates to:
  /// **'₹24,759'**
  String get welcomeExampleAmount;

  /// Sample payee.
  ///
  /// In en, this message translates to:
  /// **'Cab ride'**
  String get welcomeExampleCab;

  /// Sample amount.
  ///
  /// In en, this message translates to:
  /// **'₹184'**
  String get welcomeExampleCabAmount;

  /// Sample payee.
  ///
  /// In en, this message translates to:
  /// **'Electricity bill'**
  String get welcomeExamplePower;

  /// Sample amount.
  ///
  /// In en, this message translates to:
  /// **'₹1,264'**
  String get welcomeExamplePowerAmount;

  /// Sample payee.
  ///
  /// In en, this message translates to:
  /// **'Tea stall'**
  String get welcomeExampleTea;

  /// Sample amount.
  ///
  /// In en, this message translates to:
  /// **'₹172'**
  String get welcomeExampleTeaAmount;

  /// Sample payee.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get welcomeExampleGroceries;

  /// Sample amount.
  ///
  /// In en, this message translates to:
  /// **'₹491'**
  String get welcomeExampleGroceriesAmount;

  /// Placeholder of the mobile number field.
  ///
  /// In en, this message translates to:
  /// **'10 digits'**
  String get signInPhoneDigits;

  /// Headline of the practice card step.
  ///
  /// In en, this message translates to:
  /// **'Swipe right for yes, left for later.'**
  String get practiceTitle;

  /// Under the practice headline.
  ///
  /// In en, this message translates to:
  /// **'When Fincy is not sure, it asks. Try it on this card.'**
  String get practiceBody;

  /// Sample payee on the practice card.
  ///
  /// In en, this message translates to:
  /// **'Example: Ramesh Kumar'**
  String get practiceWho;

  /// Sample question on the practice card.
  ///
  /// In en, this message translates to:
  /// **'₹640 for groceries?'**
  String get practiceQuestion;

  /// Sample reason on the practice card.
  ///
  /// In en, this message translates to:
  /// **'Yesterday, 9:42 pm. Your last 4 payments to Ramesh were groceries.'**
  String get practiceWhy;

  /// Practice card: right answer.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get practiceYes;

  /// Practice card: left answer.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get practiceLater;

  /// After swiping the practice card right.
  ///
  /// In en, this message translates to:
  /// **'That is a yes. Fincy saves it and learns.'**
  String get practiceDoneYes;

  /// After swiping the practice card left.
  ///
  /// In en, this message translates to:
  /// **'Left for later. Fincy asks again.'**
  String get practiceDoneLater;

  /// Headline on the SMS disclosure's card.
  ///
  /// In en, this message translates to:
  /// **'Your messages stay on this phone.'**
  String get disclosurePromise;

  /// On the lock screen's card.
  ///
  /// In en, this message translates to:
  /// **'Touch to unlock'**
  String get lockTouch;

  /// Label over made-up sample data.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get emailSampleLabel;

  /// Made-up sender in the email drawing.
  ///
  /// In en, this message translates to:
  /// **'From alerts@yourbank.com'**
  String get emailSampleFrom;

  /// Made-up subject.
  ///
  /// In en, this message translates to:
  /// **'Transaction alert for card ••1234'**
  String get emailSampleSubject;

  /// Made-up amount.
  ///
  /// In en, this message translates to:
  /// **'₹1,299'**
  String get emailSampleAmount;

  /// Made-up payee.
  ///
  /// In en, this message translates to:
  /// **'Online shopping'**
  String get emailSamplePayee;

  /// Title of a drawn notification.
  ///
  /// In en, this message translates to:
  /// **'A payment app'**
  String get notifSampleApp1;

  /// Made-up notification.
  ///
  /// In en, this message translates to:
  /// **'You paid ₹180 to a tea stall'**
  String get notifSample1;

  /// Title of a drawn notification.
  ///
  /// In en, this message translates to:
  /// **'Your bank app'**
  String get notifSampleApp2;

  /// Made-up notification.
  ///
  /// In en, this message translates to:
  /// **'₹1,264 debited for electricity'**
  String get notifSample2;

  /// Clock of the drawn lock screen.
  ///
  /// In en, this message translates to:
  /// **'9:41'**
  String get notifSampleClock;

  /// Over this month's total on the import result.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}'**
  String importSpentIn(String month);

  /// Under 'Sign in to split' in the popup.
  ///
  /// In en, this message translates to:
  /// **'Your number is how friends find you.'**
  String get popupSignInWhy;

  /// The popup after an answer was saved.
  ///
  /// In en, this message translates to:
  /// **'Saved as {category}'**
  String popupSavedAs(String category);

  /// Under it: which payment.
  ///
  /// In en, this message translates to:
  /// **'{amount} to {payee}'**
  String popupSavedLine(String amount, String payee);

  /// The popup when the write failed.
  ///
  /// In en, this message translates to:
  /// **'That did not save'**
  String get popupFailedTitle;

  /// Under it.
  ///
  /// In en, this message translates to:
  /// **'Your answer, {category} for {amount}, is still here.'**
  String popupFailedBody(String category, String amount);

  /// No description provided for @settingsAlertsRowSub.
  ///
  /// In en, this message translates to:
  /// **'New payments, as they happen'**
  String get settingsAlertsRowSub;

  /// No description provided for @settingsNotificationsSub.
  ///
  /// In en, this message translates to:
  /// **'What lands in your inbox'**
  String get settingsNotificationsSub;

  /// No description provided for @settingsPrivacySub.
  ///
  /// In en, this message translates to:
  /// **'What is read, what stays'**
  String get settingsPrivacySub;

  /// No description provided for @settingsCategoriesSub.
  ///
  /// In en, this message translates to:
  /// **'Add, rename, remove'**
  String get settingsCategoriesSub;

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Messages, statements, export'**
  String get settingsData;

  /// No description provided for @settingsDataIos.
  ///
  /// In en, this message translates to:
  /// **'Statements and export'**
  String get settingsDataIos;

  /// No description provided for @settingsDataSub.
  ///
  /// In en, this message translates to:
  /// **'Read again, import or export'**
  String get settingsDataSub;

  /// No description provided for @settingsDataSubIos.
  ///
  /// In en, this message translates to:
  /// **'Import or export'**
  String get settingsDataSubIos;

  /// No description provided for @settingsAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Add a payment'**
  String get settingsAddPayment;

  /// No description provided for @settingsAddPaymentSub.
  ///
  /// In en, this message translates to:
  /// **'Cash or anything Fincy missed'**
  String get settingsAddPaymentSub;

  /// No description provided for @themePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get themePaper;

  /// No description provided for @themeInk.
  ///
  /// In en, this message translates to:
  /// **'Ink'**
  String get themeInk;

  /// No description provided for @themeMatchPhone.
  ///
  /// In en, this message translates to:
  /// **'Match the phone'**
  String get themeMatchPhone;

  /// No description provided for @themeMatchPhoneSub.
  ///
  /// In en, this message translates to:
  /// **'Switches with light and dark mode'**
  String get themeMatchPhoneSub;

  /// No description provided for @themeMatchTime.
  ///
  /// In en, this message translates to:
  /// **'Follow the time of day'**
  String get themeMatchTime;

  /// No description provided for @themeMatchTimeSub.
  ///
  /// In en, this message translates to:
  /// **'Paper by day, Ink by night'**
  String get themeMatchTimeSub;

  /// No description provided for @alertsTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on alerts'**
  String get alertsTurnOn;

  /// No description provided for @alertsHead.
  ///
  /// In en, this message translates to:
  /// **'Know the moment you pay'**
  String get alertsHead;

  /// No description provided for @alertsHeadSub.
  ///
  /// In en, this message translates to:
  /// **'Split it or change its category right from the alert.'**
  String get alertsHeadSub;

  /// No description provided for @alertsTextStays.
  ///
  /// In en, this message translates to:
  /// **'The message text never leaves this phone.'**
  String get alertsTextStays;

  /// No description provided for @securityLocked.
  ///
  /// In en, this message translates to:
  /// **'Fincy is locked behind you'**
  String get securityLocked;

  /// No description provided for @securityOpen.
  ///
  /// In en, this message translates to:
  /// **'Fincy opens without a lock'**
  String get securityOpen;

  /// No description provided for @securityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This phone cannot lock Fincy'**
  String get securityUnavailable;

  /// No description provided for @securityTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn lock off'**
  String get securityTurnOff;

  /// No description provided for @securityTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn lock on'**
  String get securityTurnOn;

  /// No description provided for @securityAfter.
  ///
  /// In en, this message translates to:
  /// **'With the lock on, Fincy asks again after a minute in the background.'**
  String get securityAfter;

  /// No description provided for @signOutStay.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get signOutStay;

  /// No description provided for @signOutAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere?'**
  String get signOutAllTitle;

  /// No description provided for @signOutAllNote.
  ///
  /// In en, this message translates to:
  /// **'Every device is signed out.'**
  String get signOutAllNote;

  /// No description provided for @deleteHeading.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone'**
  String get deleteHeading;

  /// No description provided for @deleteGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted for good'**
  String get deleteGoneTitle;

  /// No description provided for @deleteGoneAccount.
  ///
  /// In en, this message translates to:
  /// **'Your account and everything stored on our servers'**
  String get deleteGoneAccount;

  /// No description provided for @deleteGonePhone.
  ///
  /// In en, this message translates to:
  /// **'The payments on this phone'**
  String get deleteGonePhone;

  /// No description provided for @deleteKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get deleteKeep;

  /// No description provided for @accountDeletedHead.
  ///
  /// In en, this message translates to:
  /// **'Account deleted'**
  String get accountDeletedHead;

  /// No description provided for @accountDeletedTitle.
  ///
  /// In en, this message translates to:
  /// **'Go well.'**
  String get accountDeletedTitle;

  /// No description provided for @accountDeletedBody.
  ///
  /// In en, this message translates to:
  /// **'Your account and everything on our servers are deleted, and the payments on this phone are cleared.'**
  String get accountDeletedBody;

  /// No description provided for @accountDeletedStart.
  ///
  /// In en, this message translates to:
  /// **'Back to the start'**
  String get accountDeletedStart;

  /// No description provided for @privacyReadsHead.
  ///
  /// In en, this message translates to:
  /// **'Fincy reads'**
  String get privacyReadsHead;

  /// No description provided for @privacyStaysHead.
  ///
  /// In en, this message translates to:
  /// **'It stays here'**
  String get privacyStaysHead;

  /// No description provided for @privacyStays.
  ///
  /// In en, this message translates to:
  /// **'Your payments and categories stay on this phone.'**
  String get privacyStays;

  /// No description provided for @privacySplitsHead.
  ///
  /// In en, this message translates to:
  /// **'Only splits travel'**
  String get privacySplitsHead;

  /// No description provided for @privacySplits.
  ///
  /// In en, this message translates to:
  /// **'Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.'**
  String get privacySplits;

  /// No description provided for @notifyInstant.
  ///
  /// In en, this message translates to:
  /// **'Instant'**
  String get notifyInstant;

  /// No description provided for @dataInOut.
  ///
  /// In en, this message translates to:
  /// **'Bring in or take out'**
  String get dataInOut;

  /// No description provided for @dataAddByHand.
  ///
  /// In en, this message translates to:
  /// **'Add by hand'**
  String get dataAddByHand;

  /// No description provided for @gmailStoppedBanner.
  ///
  /// In en, this message translates to:
  /// **'Gmail stopped sharing bank emails'**
  String get gmailStoppedBanner;

  /// No description provided for @gmailLinkAgain.
  ///
  /// In en, this message translates to:
  /// **'Link again'**
  String get gmailLinkAgain;

  /// No description provided for @gmailLinked.
  ///
  /// In en, this message translates to:
  /// **'Gmail linked'**
  String get gmailLinked;

  /// No description provided for @emailKeepLinked.
  ///
  /// In en, this message translates to:
  /// **'Keep linked'**
  String get emailKeepLinked;

  /// No description provided for @helpSeeBanks.
  ///
  /// In en, this message translates to:
  /// **'See your banks'**
  String get helpSeeBanks;

  /// No description provided for @helpSeePrivacy.
  ///
  /// In en, this message translates to:
  /// **'See data and privacy'**
  String get helpSeePrivacy;

  /// No description provided for @helpSeePlan.
  ///
  /// In en, this message translates to:
  /// **'See your plan'**
  String get helpSeePlan;

  /// No description provided for @helpOther.
  ///
  /// In en, this message translates to:
  /// **'Other questions'**
  String get helpOther;

  /// No description provided for @rulePreview.
  ///
  /// In en, this message translates to:
  /// **'{name} is {category}'**
  String rulePreview(String name, String category);

  /// No description provided for @ruleNewCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get ruleNewCategory;

  /// No description provided for @ruleRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove rule'**
  String get ruleRemove;

  /// No description provided for @ruleForgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Forget this rule?'**
  String get ruleForgetTitle;

  /// No description provided for @ruleForgetMessage.
  ///
  /// In en, this message translates to:
  /// **'Payments to {name} may ask again. Ones you sorted one by one stay as they are.'**
  String ruleForgetMessage(String name);

  /// No description provided for @ruleForget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get ruleForget;

  /// No description provided for @ruleKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get ruleKeep;

  /// No description provided for @emailFactReads.
  ///
  /// In en, this message translates to:
  /// **'Only bank alert emails'**
  String get emailFactReads;

  /// No description provided for @emailFactStays.
  ///
  /// In en, this message translates to:
  /// **'Stays on this phone'**
  String get emailFactStays;

  /// No description provided for @helpShortTitle.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpShortTitle;

  /// No description provided for @helpTopic1.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get helpTopic1;

  /// No description provided for @helpTopic2.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get helpTopic2;

  /// No description provided for @helpTopic3.
  ///
  /// In en, this message translates to:
  /// **'Splits'**
  String get helpTopic3;

  /// No description provided for @helpTopic4.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get helpTopic4;

  /// A day heading in another year, for example Tuesday, 8 December 2025.
  ///
  /// In en, this message translates to:
  /// **'{day} {year}'**
  String dayWithYear(String day, String year);

  /// A day with no money in.
  ///
  /// In en, this message translates to:
  /// **'Nothing received'**
  String get calendarNoReceived;

  /// Receipt section: payments that are not spending.
  ///
  /// In en, this message translates to:
  /// **'Not in the total'**
  String get todayNotCounted;

  /// Trends: the spending of the months on show added up
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{One month: {total}} other{{count} months: {total}}}'**
  String trendsYearTotal(int count, String total);

  /// No description provided for @planCompareLink.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get planCompareLink;

  /// No description provided for @planCompareTitle.
  ///
  /// In en, this message translates to:
  /// **'Free and Premium'**
  String get planCompareTitle;

  /// No description provided for @planComparePrices.
  ///
  /// In en, this message translates to:
  /// **'{yearly} a year or {monthly} a month'**
  String planComparePrices(String yearly, String monthly);

  /// No description provided for @planFreeKeeps.
  ///
  /// In en, this message translates to:
  /// **'Free keeps'**
  String get planFreeKeeps;

  /// No description provided for @planKeepHome.
  ///
  /// In en, this message translates to:
  /// **'Home and this month\'s spending'**
  String get planKeepHome;

  /// No description provided for @planKeepPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments and search, last {months} months'**
  String planKeepPayments(int months);

  /// No description provided for @planKeepSorting.
  ///
  /// In en, this message translates to:
  /// **'Automatic sorting'**
  String get planKeepSorting;

  /// No description provided for @planKeepInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights for this and last month'**
  String get planKeepInsights;

  /// No description provided for @planKeepBudget.
  ///
  /// In en, this message translates to:
  /// **'One overall budget'**
  String get planKeepBudget;

  /// No description provided for @planKeepSplits.
  ///
  /// In en, this message translates to:
  /// **'{free} splits a day, then {wait} more after a 10 second wait'**
  String planKeepSplits(int free, int wait);

  /// No description provided for @planUsageSplits.
  ///
  /// In en, this message translates to:
  /// **'Splits today'**
  String get planUsageSplits;

  /// No description provided for @planUsageOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit}'**
  String planUsageOf(int used, int limit);

  /// No description provided for @planUsageHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get planUsageHistory;

  /// No description provided for @planUsageLast.
  ///
  /// In en, this message translates to:
  /// **'Last {months} months'**
  String planUsageLast(int months);

  /// No description provided for @planUsageBudgets.
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get planUsageBudgets;

  /// No description provided for @planUsageOne.
  ///
  /// In en, this message translates to:
  /// **'One overall'**
  String get planUsageOne;

  /// No description provided for @planTableWhat.
  ///
  /// In en, this message translates to:
  /// **'What you get'**
  String get planTableWhat;

  /// No description provided for @planTableYours.
  ///
  /// In en, this message translates to:
  /// **'Yours'**
  String get planTableYours;

  /// No description provided for @planTableHome.
  ///
  /// In en, this message translates to:
  /// **'Home, payments and search'**
  String get planTableHome;

  /// No description provided for @planTableInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights, this and last month'**
  String get planTableInsights;

  /// No description provided for @planTableMonths.
  ///
  /// In en, this message translates to:
  /// **'{months} mo'**
  String planTableMonths(int months);

  /// No description provided for @planTableAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get planTableAll;

  /// No description provided for @planTableTrends.
  ///
  /// In en, this message translates to:
  /// **'Trends and cash flow'**
  String get planTableTrends;

  /// No description provided for @planTableYear.
  ///
  /// In en, this message translates to:
  /// **'Year view'**
  String get planTableYear;

  /// No description provided for @planTableCategory.
  ///
  /// In en, this message translates to:
  /// **'Category budgets'**
  String get planTableCategory;

  /// No description provided for @planTableRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring detection'**
  String get planTableRecurring;

  /// No description provided for @planTableExport.
  ///
  /// In en, this message translates to:
  /// **'CSV export'**
  String get planTableExport;

  /// No description provided for @planTableSplits.
  ///
  /// In en, this message translates to:
  /// **'Splits a day'**
  String get planTableSplits;

  /// No description provided for @planTableSplitsFree.
  ///
  /// In en, this message translates to:
  /// **'{free} + {wait}'**
  String planTableSplitsFree(int free, int wait);

  /// No description provided for @planTableNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get planTableNoLimit;

  /// No description provided for @planIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get planIncluded;

  /// No description provided for @planNotIncluded.
  ///
  /// In en, this message translates to:
  /// **'Not included'**
  String get planNotIncluded;

  /// No description provided for @paywallYearlyName.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get paywallYearlyName;

  /// No description provided for @paywallMonthlyName.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get paywallMonthlyName;

  /// No description provided for @paywallYearlySave.
  ///
  /// In en, this message translates to:
  /// **'Billed once a year · Save 33%'**
  String get paywallYearlySave;

  /// No description provided for @deleteOwed.
  ///
  /// In en, this message translates to:
  /// **'{amount} is still owed to you.'**
  String deleteOwed(String amount);

  /// No description provided for @deleteOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe {amount}.'**
  String deleteOwe(String amount);

  /// No description provided for @deleteSettleFirst.
  ///
  /// In en, this message translates to:
  /// **'Settle up first'**
  String get deleteSettleFirst;

  /// No description provided for @deleteOpenSplits.
  ///
  /// In en, this message translates to:
  /// **'Open splits'**
  String get deleteOpenSplits;

  /// No description provided for @budgetsMonthLeft.
  ///
  /// In en, this message translates to:
  /// **'Month: {amount} left'**
  String budgetsMonthLeft(String amount);

  /// No description provided for @categoryPayments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} in {month}'**
  String categoryPayments(int count, String month);

  /// No description provided for @termsSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get termsSummaryTitle;

  /// No description provided for @termsSummary.
  ///
  /// In en, this message translates to:
  /// **'Fincy keeps your payments and categories on this phone. Splits with people on Fincy are kept on our server.'**
  String get termsSummary;

  /// Under the big count on the Linked payments card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{set of payments looks like one} other{sets of payments look like one}}'**
  String linkedSetsWords(int count);

  /// Under the name on a suggestion tile: how many payments and their net.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} · {amount}'**
  String linkedDeckLine(int count, String amount);

  /// Title when only the date filter hides matches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Nothing in these dates, but 1 at another time} other{Nothing in these dates, but {count} at other times}}'**
  String transactionsNearDates(int count);

  /// Near miss: what one payee was paid. A sentence without its full stop.
  ///
  /// In en, this message translates to:
  /// **'{who} took {amount}'**
  String transactionsNearTook(String who, String amount);

  /// Near miss: what one payer sent.
  ///
  /// In en, this message translates to:
  /// **'{who} sent {amount}'**
  String transactionsNearSent(String who, String amount);

  /// Near miss: total paid.
  ///
  /// In en, this message translates to:
  /// **'You paid {amount}'**
  String transactionsNearPaidOut(String amount);

  /// Near miss: total received.
  ///
  /// In en, this message translates to:
  /// **'You received {amount}'**
  String transactionsNearGotIn(String amount);

  /// Closes a near miss sentence.
  ///
  /// In en, this message translates to:
  /// **'{words}.'**
  String transactionsNearSentence(String words);

  /// Spoken heading of the habits table's totals column
  ///
  /// In en, this message translates to:
  /// **'All, rounded to whole rupees'**
  String get habitsAllRounded;

  /// Balance checks: heading of the account list when there is no gap
  ///
  /// In en, this message translates to:
  /// **'By account'**
  String get balanceByAccount;

  /// The range picker's button when it shows a summary.
  ///
  /// In en, this message translates to:
  /// **'Show {range}'**
  String dateShow(String range);

  /// Under the range total.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{spent · 1 payment} other{spent · {count} payments}}'**
  String transactionsRangeSpent(int count);

  /// Under the range total when Received is on.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{received · 1 payment} other{received · {count} payments}}'**
  String transactionsRangeReceived(int count);

  /// Under the missing total.
  ///
  /// In en, this message translates to:
  /// **'spent and not counted yet'**
  String get statementSpentMissing;

  /// Under the missing total when only money came in.
  ///
  /// In en, this message translates to:
  /// **'received and not counted yet'**
  String get statementReceivedMissing;

  /// Under the spent total.
  ///
  /// In en, this message translates to:
  /// **'Also {amount} received'**
  String statementAlsoReceived(String amount);

  /// Unticks every missing payment.
  ///
  /// In en, this message translates to:
  /// **'Untick all'**
  String get statementUntickAll;

  /// Ticks every missing payment.
  ///
  /// In en, this message translates to:
  /// **'Tick all'**
  String get statementTickAll;

  /// A statement line with no payee.
  ///
  /// In en, this message translates to:
  /// **'No name'**
  String get statementNoName;

  /// No description provided for @settleChangedSquare.
  ///
  /// In en, this message translates to:
  /// **'The balance changed: you are all square now.'**
  String get settleChangedSquare;

  /// No description provided for @settleChangedTheyOwe.
  ///
  /// In en, this message translates to:
  /// **'The balance changed: {name} now owes you {amount}.'**
  String settleChangedTheyOwe(String name, String amount);

  /// No description provided for @settleChangedYouOwe.
  ///
  /// In en, this message translates to:
  /// **'The balance changed: you now owe {name} {amount}.'**
  String settleChangedYouOwe(String name, String amount);

  /// No description provided for @splitNoShareTitle.
  ///
  /// In en, this message translates to:
  /// **'No share'**
  String get splitNoShareTitle;

  /// No description provided for @splitNoShareMessage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} has no share: they were added after the amounts were set.} other{{names} have no share: they were added after the amounts were set.}}'**
  String splitNoShareMessage(String names, int count);

  /// No description provided for @splitNoShareSave.
  ///
  /// In en, this message translates to:
  /// **'Save without them'**
  String get splitNoShareSave;

  /// No description provided for @splitNoShareChange.
  ///
  /// In en, this message translates to:
  /// **'Change the split'**
  String get splitNoShareChange;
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
