import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/full_screen_gate.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import '../profile/profile_providers.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// The free-plan wait before the 4th and 5th split of a day (decision #65).
/// Asks the server for a ticket, counts 10 seconds with dot digits, then
/// pops the ticket so the split can be saved with `waited: true`. Popping
/// without a ticket cancels the save.
class CountdownPage extends ConsumerStatefulWidget {
  const CountdownPage({super.key});

  @override
  ConsumerState<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends ConsumerState<CountdownPage> {
  String? _ticket;
  bool _failed = false;
  int _remaining = SplitsTokens.waitSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final ticket = await ref.read(splitsRepositoryProvider).ticket();
      if (!mounted) return;
      setState(() {
        _ticket = ticket;
        _remaining = SplitsTokens.waitSeconds;
      });
      // Counted from when the ticket arrived: the server issued it earlier,
      // so it is at least 10 seconds old by the time the button is enabled.
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _remaining--);
        if (_remaining <= 0) timer.cancel();
      });
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The rings with the draining dot arc and the seconds left.
  Widget _countdown(
    AppLocalizations l10n,
    FincyColors colors,
    TextTheme text,
  ) => Semantics(
    liveRegion: true,
    label: l10n.splitsWaitSemantics(_remaining),
    child: ExcludeSemantics(
      child: Stack(
        alignment: Alignment.center,
        children: [
          DotArc(
            total: SplitsTokens.arcDots,
            lit: (SplitsTokens.arcDots * _remaining / SplitsTokens.waitSeconds)
                .round(),
            teal: SplitsTokens.arcDots,
            radius: SplitsTokens.arcRadius,
          ),
          Rings(
            size: SplitsTokens.countdownRings,
            ringCount: 2,
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DotDigits('$_remaining'),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.splitsWaitSeconds,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final ticket = _ticket;

    final Widget content;
    if (_failed) {
      content = ErrorState(
        title: l10n.splitsWaitErrorTitle,
        message: l10n.splitsErrorMessage,
        actionLabel: l10n.splitsErrorRetry,
        onAction: _load,
        secondaryLabel: l10n.splitsNotNow,
        onSecondary: () => context.pop(),
      );
    } else if (ticket == null) {
      content = LoadingState(message: l10n.splitsWaitLoading);
    } else {
      content = Column(
        children: [
          // The user's orb on top, the timer centred in the space below it;
          // scrolls when large text outgrows a small phone.
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: Space.s24),
                        child: Orb(
                          id: 'me',
                          hue: ref.watch(profileProvider).value?.orbHue,
                          size: SplitsTokens.personOrb,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Space.s24,
                        ),
                        child: _countdown(l10n, colors, text),
                      ),
                      const SizedBox.shrink(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Capped, so large text on a small phone scrolls the actions
          // instead of overflowing.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * actionsShare,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.splitsWaitTitle,
                      textAlign: TextAlign.center,
                      style: text.titleLarge,
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.splitsWaitBody,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge!.copyWith(color: colors.text2),
                  ),
                  const SizedBox(height: Space.s24),
                  FincyButton(
                    label: l10n.splitsGoUnlimited,
                    onPressed: () => context.push(Routes.paywall),
                  ),
                  const SizedBox(height: Space.s12),
                  FincyButton(
                    label: l10n.splitsSave,
                    kind: FincyButtonKind.secondary,
                    onPressed: _remaining > 0
                        ? null
                        : () => context.pop(ticket),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: colors.bg,
      body: FullScreenGate(child: content),
    );
  }
}
