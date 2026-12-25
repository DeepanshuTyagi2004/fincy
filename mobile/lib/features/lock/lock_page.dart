import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../auth/auth_widgets.dart';
import 'app_lock.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/lock_tokens.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/reveal.dart';

/// Covers the app until the phone confirms the owner (biometric, with the
/// device PIN as the fallback). Asks once when it opens, then on the button.
/// A phone with no screen lock has nothing to ask: the app opens.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key});

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> {
  bool _busy = false;
  bool _failed = false;
  bool _noLock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_unlock()));
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
      _noLock = false;
    });
    final reason = AppLocalizations.of(context).lockReason;
    final result = await ref.read(authenticatorProvider).authenticate(reason);
    if (!mounted) return;
    if (result != UnlockResult.success) {
      // The owner turned the lock on, so a phone that can no longer check
      // (screen lock removed) keeps Fincy locked instead of opening it.
      setState(() {
        _busy = false;
        _failed = result == UnlockResult.failed;
        _noLock = result == UnlockResult.unavailable;
      });
      return;
    }
    ref.read(authStateProvider.notifier).ready();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void unlock() => unawaited(_unlock());
    return FirstRunScaffold(
      hero: Semantics(
        container: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            end:
                MediaQuery.sizeOf(context).height *
                (_noLock || _failed
                    ? LockTokens.cardShareWithNote
                    : LockTokens.cardShare),
          ),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : FincyDurations.m,
          builder: (context, height, _) => FirstRunSilkCard(
            minHeight: height,
            onTap: unlock,
            children: [
              FirstRunHero(
                title: l10n.lockWelcome,
                subtitle: l10n.lockBody,
                color: FirstRunSilkCard.ink,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s24),
                child: Icon(Icons.fingerprint, size: FirstRunTokens.bigGlyph),
              ),
              PosterText(
                l10n.lockTouch,
                style: FincyType.say48.copyWith(color: FirstRunSilkCard.ink),
              ),
            ],
          ),
        ),
      ),
      actions: [
        // Pinned with the button: under a tall card it would start off screen.
        // One action, so no gap stays when there is nothing to say.
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Reveal(
              child: _noLock || _failed
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: Space.s8),
                      child: AuthError(
                        _noLock ? l10n.lockUnavailable : l10n.lockFailed,
                      ),
                    )
                  : null,
            ),
            FincyButton(
              label: l10n.lockButton,
              kind: FincyButtonKind.text,
              busy: _busy,
              onPressed: unlock,
            ),
          ],
        ),
      ],
    );
  }
}
