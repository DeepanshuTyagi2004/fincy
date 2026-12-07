import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import '../auth/auth_widgets.dart';
import 'app_lock.dart';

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
    return FirstRunScaffold(
      hero: FirstRunHero(
        title: l10n.lockTitle,
        subtitle: l10n.lockWelcome,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.lockRings,
          center: Orb(
            id: 'me',
            size: FirstRunTokens.lockOrb,
            label: l10n.appName,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.lockAngles[0],
              l10n.lockChipLocked,
              icon: Icons.lock_outline,
            ),
            firstRunSatellite(FirstRunTokens.lockAngles[1], l10n.lockChipPhone),
            firstRunSatellite(
              FirstRunTokens.lockAngles[2],
              l10n.lockChipHidden,
            ),
          ],
        ),
      ),
      body: [
        const _TouchCard(),
        if (_noLock || _failed)
          Padding(
            padding: const EdgeInsets.only(top: Space.s12),
            child: AuthError(_noLock ? l10n.lockUnavailable : l10n.lockFailed),
          ),
      ],
      actions: [
        FincyButton(
          label: l10n.lockButton,
          icon: Icons.fingerprint,
          busy: _busy,
          onPressed: () => unawaited(_unlock()),
        ),
        FincyButton(
          label: l10n.lockUsePin,
          kind: FincyButtonKind.text,
          onPressed: _busy ? null : () => unawaited(_unlock()),
        ),
      ],
    );
  }
}

/// The prototype's "Touch to unlock" card under the title.
class _TouchCard extends StatelessWidget {
  const _TouchCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return GlassPanel(
      padding: const EdgeInsets.all(Space.s16),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
              border: Border.all(color: colors.accent),
            ),
            child: SizedBox.square(
              dimension: LockPageTokens.cardIcon,
              child: Icon(
                Icons.shield_outlined,
                size: LockPageTokens.cardIcon / 2,
                color: colors.accent,
              ),
            ),
          ),
          const SizedBox(width: Space.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.lockCardTitle, style: text.titleLarge),
                const SizedBox(height: Space.s4),
                Text(
                  l10n.lockBody,
                  style: text.bodyMedium!.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
