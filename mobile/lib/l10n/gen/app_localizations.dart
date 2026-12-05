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
