import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/theme/fincy_theme.dart';
import 'l10n/gen/app_localizations.dart';

void main() {
  runApp(const FincyApp());
}

/// Placeholder shell so the app builds between tasks; replaced by the real
/// app shell and router in Task 7.
class FincyApp extends StatelessWidget {
  const FincyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      theme: FincyTheme.light(),
      darkTheme: FincyTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: Text(
              AppLocalizations.of(context).appName,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ),
      ),
    );
  }
}
