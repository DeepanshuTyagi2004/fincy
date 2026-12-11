import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/alerts/payment_popup.dart';
import '../features/profile/profile_providers.dart' show themeModeProvider;
import '../l10n/gen/app_localizations.dart';
import '../platform/contract.g.dart' show FincyHostApi;
import 'engine_container.dart';
import 'popup_launch.dart';
import 'theme/fincy_theme.dart';

/// The payment id and action in the popup entrypoint's arguments
/// (`[txnId, action]`, or `[txnId, action, paise, payee]` with the header's
/// text); null for anything else. A paise that is not a positive number, or a
/// blank payee, leaves the header out: the popup still opens.
PopupLaunch? parsePopupArgs(List<String> args) {
  if (args.length != 2 && args.length != 4) return null;
  final launch = parsePopupRoute('fincy://popup/${args[1]}/${args[0]}');
  if (launch == null || args.length == 2) return launch;
  final paise = int.tryParse(args[2]);
  final payee = args[3].trim();
  if (paise == null || paise <= 0 || payee.isEmpty) return launch;
  return PopupLaunch(launch.txnId, launch.action, paise: paise, payee: payee);
}

/// The popup engine's whole run, behind the `fincyPopupMain` entrypoint in
/// `main.dart` (it needs the plugins, so it stays there): parses [args] first
/// (bad ones close without touching the ledger), opens the container through
/// [open] (not headless: an app-locked user counts as locked, and the popup
/// asks for the unlock), then shows the popup. The sheet itself ([PopupShellApp],
/// header and blank chips) is on screen before [open] returns, so the popup
/// feels instant. The popup never reads
/// messages, so it never takes the ingest lease.
///
/// Whatever goes wrong, the activity is closed: a popup with nothing on it
/// must not stay over the user's app.
Future<void> runPopupEntry({
  required List<String> args,
  required FincyHostApi host,
  required Future<OpenedContainer> Function() open,
  void Function(Widget app) show = runApp,
}) async {
  final launch = parsePopupArgs(args);
  if (launch == null) return _close(host);
  var closing = false;
  // One close, whichever stage asks (a second tap or swipe must not repeat it).
  Future<void> closeOnce() async {
    if (closing) return;
    closing = true;
    await _close(host);
  }

  show(PopupShellApp(launch: launch, onClose: closeOnce));
  final ProviderContainer container;
  try {
    container = (await open()).container;
  } on Object {
    // The error text may carry paths or key material: never shown or logged.
    return closeOnce();
  }
  show(
    UncontrolledProviderScope(
      container: container,
      child: PopupApp(
        launch: launch,
        onClose: closeOnce,
        onOpenApp: (route) => host.openAppAt(route).ignore(),
      ),
    ),
  );
}

Future<void> _close(FincyHostApi host) async {
  try {
    await host.closePopup();
  } on Object {
    // Nothing else to do: the user's Back closes it.
  }
}

/// The app both [PopupShellApp] and [PopupApp] draw: transparent, Fincy theme,
/// so the swap from one to the other shows no jump.
Widget _popupMaterialApp({
  required ThemeMode themeMode,
  required Widget home,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  onGenerateTitle: (context) => AppLocalizations.of(context).appName,
  theme: FincyTheme.light(),
  darkTheme: FincyTheme.dark(),
  themeMode: themeMode,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// The popup's sheet before the ledger has opened: no providers exist yet, so
/// the theme follows the platform brightness, as `ThemeMode.system` does (the real app then follows the
/// user's choice; the same in the common "system" case).
class PopupShellApp extends StatelessWidget {
  const PopupShellApp({super.key, required this.launch, required this.onClose});

  final PopupLaunch launch;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => _popupMaterialApp(
    themeMode: ThemeMode.system,
    home: PopupShell(
      action: launch.action,
      paise: launch.paise,
      payee: launch.payee,
      onClose: onClose,
    ),
  );
}

/// The popup on a transparent app with the Fincy theme.
class PopupApp extends ConsumerWidget {
  const PopupApp({
    super.key,
    required this.launch,
    required this.onClose,
    required this.onOpenApp,
  });

  final PopupLaunch launch;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _popupMaterialApp(
    themeMode: ref.watch(themeModeProvider),
    home: PaymentPopup(
      txnId: launch.txnId,
      action: launch.action,
      paise: launch.paise,
      payee: launch.payee,
      onClose: onClose,
      onOpenApp: onOpenApp,
    ),
  );
}
