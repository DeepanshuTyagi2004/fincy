import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import 'app_lock.dart';

/// Keeps the screen out of the app switcher while the app lock is on: covers
/// it whenever the app is not in front, and asks the phone to keep no picture
/// of it (Android 13 and newer, where that picture can be taken before the
/// cover is drawn).
class PrivacyCover extends ConsumerStatefulWidget {
  const PrivacyCover({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PrivacyCover> createState() => _PrivacyCoverState();
}

class _PrivacyCoverState extends ConsumerState<PrivacyCover>
    with WidgetsBindingObserver {
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      appLockProvider,
      (_, on) => unawaited(_tellPhone(on)),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _tellPhone(bool hide) async {
    try {
      await ref.read(hostApiProvider).setHideInRecents(hide);
    } on Object {
      // The cover still applies.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      setState(() => _away = state != AppLifecycleState.resumed);

  @override
  Widget build(BuildContext context) {
    final covered = ref.watch(appLockProvider) && _away;
    final colors = context.fincyColors;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (covered)
          Material(
            key: const Key('privacy-cover'),
            color: colors.bg,
            child: const _Cover(),
          ),
      ],
    );
  }
}

/// The name and that nothing is shown; no figure is read for it.
class _Cover extends StatelessWidget {
  const _Cover();

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Fincy', style: FincyType.n74.copyWith(color: colors.text)),
            const SizedBox(height: Space.s16),
            Text(
              AppLocalizations.of(context).privacyCoverHidden,
              style: FincyType.p.copyWith(color: colors.soft),
            ),
          ],
        ),
      ),
    );
  }
}
