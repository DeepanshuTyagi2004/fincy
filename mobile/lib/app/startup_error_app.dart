import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../l10n/gen/app_localizations.dart';
import '../widgets/fincy_scaffold.dart';
import '../widgets/states.dart';
import 'theme/fincy_theme.dart';

/// Shown when the app could not open its data at launch. Says so and offers
/// "Try again", which runs [retry]: a [Widget] back replaces this screen, null
/// means it failed again. No error text is shown, it could carry paths or keys.
class StartupErrorApp extends StatefulWidget {
  const StartupErrorApp({super.key, required this.retry});

  final Future<Widget?> Function() retry;

  @override
  State<StartupErrorApp> createState() => _StartupErrorAppState();
}

class _StartupErrorAppState extends State<StartupErrorApp> {
  Widget? _started;
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    _retrying = true;
    final started = await widget.retry();
    _retrying = false;
    if (started != null && mounted) setState(() => _started = started);
  }

  @override
  Widget build(BuildContext context) =>
      _started ??
      MaterialApp(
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
          builder: (context) {
            final l10n = AppLocalizations.of(context);
            return FincyScaffold(
              body: ErrorState(
                title: l10n.startupErrorTitle,
                message: l10n.startupErrorMessage,
                actionLabel: l10n.startupErrorRetry,
                onAction: _retry,
              ),
            );
          },
        ),
      );
}
