import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/orb.dart';
import '../../widgets/pill.dart';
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s48),
            Center(
              child: Orb(id: 'me', size: Sizes.heroOrb, label: l10n.appName),
            ),
            const SizedBox(height: Space.s16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                FincyPill(label: l10n.lockChipLocked, icon: Icons.lock_outline),
                FincyPill(label: l10n.lockChipPhone),
                FincyPill(label: l10n.lockChipHidden),
              ],
            ),
            const SizedBox(height: Space.s32),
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
              l10n.lockBody,
              textAlign: TextAlign.center,
              style: text.bodyLarge!.copyWith(color: colors.text2),
            ),
            if (_noLock) ...[
              const SizedBox(height: Space.s16),
              AuthError(l10n.lockUnavailable),
            ],
            if (_failed) ...[
              const SizedBox(height: Space.s16),
              AuthError(l10n.lockFailed),
            ],
            const SizedBox(height: Space.s32),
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
    );
  }
}
