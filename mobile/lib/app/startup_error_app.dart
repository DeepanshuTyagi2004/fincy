import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../l10n/gen/app_localizations.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/fincy_scaffold.dart';
import '../widgets/states.dart';
import 'theme/fincy_theme.dart';

/// Shown when the app could not open its data at launch. Says so and offers
/// "Try again", which runs [retry]. The widget it returns replaces this
/// screen: the app, or a new [StartupErrorApp] when it failed again (of
/// whatever kind). When [keyStoreFailed], the secure storage did not respond:
/// the screen says so and also offers "Start fresh", which after a confirm
/// runs [startFresh] the same way. No error text is shown, it could carry
/// paths or keys.
class StartupErrorApp extends StatefulWidget {
  const StartupErrorApp({
    super.key,
    required this.retry,
    required this.startFresh,
    this.keyStoreFailed = false,
  });

  final Future<Widget> Function() retry;
  final Future<Widget> Function() startFresh;
  final bool keyStoreFailed;

  @override
  State<StartupErrorApp> createState() => _StartupErrorAppState();
}

class _StartupErrorAppState extends State<StartupErrorApp> {
  Widget? _started;
  bool _busy = false;
  bool _confirming = false;

  Future<void> _run(Future<Widget> Function() open) async {
    if (_busy) return;
    setState(() => _busy = true);
    final next = await open();
    if (mounted) {
      setState(() {
        _busy = false;
        _started = next;
      });
    }
  }

  Future<void> _startFresh(BuildContext context) async {
    if (_busy || _confirming) return;
    _confirming = true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmDestructive(
      context,
      title: l10n.startFreshConfirmTitle,
      goes: l10n.startFreshGoes,
      note: l10n.startFreshNote,
      confirmLabel: l10n.startupStartFresh,
      cancelLabel: l10n.cancel,
    );
    _confirming = false;
    if (confirmed && mounted) await _run(widget.startFresh);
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
                title: widget.keyStoreFailed
                    ? l10n.startupKeyErrorTitle
                    : l10n.startupErrorTitle,
                message: widget.keyStoreFailed
                    ? l10n.startupKeyErrorMessage
                    : l10n.startupErrorMessage,
                busy: _busy,
                actionLabel: l10n.startupErrorRetry,
                onAction: () => _run(widget.retry),
                secondaryLabel: widget.keyStoreFailed
                    ? l10n.startupStartFresh
                    : null,
                onSecondary: widget.keyStoreFailed
                    ? () => _startFresh(context)
                    : null,
              ),
            );
          },
        ),
      );
}
