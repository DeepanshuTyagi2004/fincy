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
}
