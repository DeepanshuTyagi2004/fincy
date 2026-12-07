import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/orb.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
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
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return FincyScaffold(
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s24,
                Space.screen,
                Space.s24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Rings(
                      size: LockPageTokens.ringsSize,
                      center: Orb(
                        id: 'me',
                        size: LockPageTokens.orb,
                        label: l10n.appName,
                      ),
                      satellites: [
                        RingSatellite(
                          angle: LockPageTokens.lockedAngle,
                          child: Satellite(
                            leading: Icon(
                              Icons.lock_outline,
                              size: Sizes.pillIcon,
                              color: colors.text,
                            ),
                            label: l10n.lockChipLocked,
                          ),
                        ),
                        RingSatellite(
                          angle: LockPageTokens.phoneAngle,
                          child: Satellite(label: l10n.lockChipPhone),
                        ),
                        RingSatellite(
                          angle: LockPageTokens.hiddenAngle,
                          child: Satellite(label: l10n.lockChipHidden),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s24),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.lockTitle,
                      textAlign: TextAlign.center,
                      style: text.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.lockWelcome,
                    textAlign: TextAlign.center,
                    style: text.bodyLarge!.copyWith(color: colors.text2),
                  ),
                  const SizedBox(height: Space.s24),
                  GlassPanel(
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
                              Text(
                                l10n.lockCardTitle,
                                style: text.titleLarge,
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                l10n.lockBody,
                                style: text.bodyMedium!.copyWith(
                                  color: colors.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_noLock) ...[
                    const SizedBox(height: Space.s16),
                    AuthError(l10n.lockUnavailable),
                  ],
                  if (_failed) ...[
                    const SizedBox(height: Space.s16),
                    AuthError(l10n.lockFailed),
                  ],
                  const Spacer(),
                  const SizedBox(height: Space.s24),
                  FincyButton(
                    label: l10n.lockButton,
                    icon: Icons.fingerprint,
                    onPressed: _busy ? null : () => unawaited(_unlock()),
                  ),
                  FincyButton(
                    label: l10n.lockUsePin,
                    kind: FincyButtonKind.text,
                    onPressed: _busy ? null : () => unawaited(_unlock()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
