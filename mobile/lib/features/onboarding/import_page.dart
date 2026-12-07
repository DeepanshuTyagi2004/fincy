import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show ImportProgress;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../auth/auth_widgets.dart';
import '../banks/supported_banks_page.dart';
import 'onboarding_flow.dart';

/// Progress of the history import right after SMS access is granted. The
/// import belongs to the app-scoped controller, so leaving this page never
/// stops it.
///
/// With [step] the page is the last sign-up step: its button ends the first
/// run instead of going Home directly.
class ImportPage extends ConsumerStatefulWidget {
  const ImportPage({super.key, this.step});

  final OnboardingStep? step;

  @override
  ConsumerState<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends ConsumerState<ImportPage> {
  /// A "Try again" is running (held for at least [FincyDurations.retryHold]
  /// so a quick failure still reads as a new attempt).
  bool _retrying = false;
  bool _tried = false;

  /// When the last retry failed again; null until it does.
  DateTime? _failedAt;

  Future<void> _retry() async {
    setState(() {
      _retrying = true;
      _tried = true;
      _failedAt = null;
    });
    unawaited(ref.read(importControllerProvider.notifier).start());
    await Future<void>.delayed(FincyDurations.retryHold);
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(importControllerProvider, (_, next) {
      if (_tried && next is ImportFailed) {
        setState(() => _failedAt = DateTime.now());
      }
    });
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final step = widget.step;
    final failed = status is ImportFailed || _retrying;
    final denied = status is ImportPermissionMissing;
    final progress = switch (status) {
      ImportRunning(:final progress) ||
      ImportRescanning(:final progress) ||
      ImportDone(:final progress) => progress,
      _ => null,
    };

    final (title, subtitle, rings) = failed
        ? (l10n.importFailedTitle, l10n.importFailedMessage, _failedRings(l10n))
        : denied
        ? (
            l10n.importPermissionTitle,
            l10n.importPermissionMessage,
            _deniedRings(l10n),
          )
        : (
            switch (status) {
              ImportDone() => l10n.importTitleDone,
              ImportRescanning() => l10n.importRescanTitle,
              _ => l10n.importTitleRunning,
            },
            status is ImportRescanning ? l10n.importRescanBody : null,
            _progressRings(l10n, progress, status is ImportDone),
          );

    final failedAt = _failedAt;
    return FirstRunScaffold(
      hero: FirstRunHero(title: title, subtitle: subtitle, rings: rings),
      body: [
        if (failed && failedAt != null)
          KeyedSubtree(
            key: ValueKey(failedAt),
            child: AuthError(
              l10n.importStillFailedAt(
                l10n.importStillFailed,
                MaterialLocalizations.of(
                  context,
                ).formatTimeOfDay(TimeOfDay.fromDateTime(failedAt)),
              ),
            ),
          ),
        if (!failed && denied) ...[
          FirstRunLabel(l10n.importStillWorks),
          FirstRunRow(
            icon: Icons.add,
            title: l10n.importWorksAdd,
            body: l10n.importWorksAddBody,
          ),
          FirstRunRow(
            icon: Icons.group_outlined,
            title: l10n.importWorksSplit,
            body: l10n.importWorksSplitBody,
          ),
          FirstRunRow(
            icon: Icons.track_changes,
            title: l10n.importWorksBudgets,
            body: l10n.importWorksBudgetsBody,
          ),
        ],
        // The tiles show from the first frame (at 0), so the screen does not
        // jump when the first count arrives.
        if (!failed && !denied) ...[
          _Tiles(progress?.parsed ?? 0, progress?.duplicates ?? 0),
          if (status is ImportDone)
            FirstRunRow(
              icon: Icons.check,
              title: l10n.importDoneHead,
              body: l10n.importDoneBody,
            )
          else
            FirstRunText(l10n.importHint, centered: true),
          if (status is ImportDone) ..._foundBanks(l10n),
        ],
      ],
      actions: [
        if (failed)
          FincyButton(
            label: _retrying ? l10n.importRetrying : l10n.importRetry,
            kind: FincyButtonKind.secondary,
            busy: _retrying,
            onPressed: () => unawaited(_retry()),
          ),
        // In the sign-up flow the SMS step is behind us; the redirect would
        // send this button straight back.
        if (!failed && denied && step == null)
          FincyButton(
            label: l10n.disclosureAllow,
            kind: FincyButtonKind.secondary,
            onPressed: () => context.go('/onboarding/sms'),
          ),
        FincyButton(
          label: l10n.importContinue,
          onPressed: () => step == null
              ? context.go('/home')
              : unawaited(ref.read(onboardingFlowProvider).advance(step)),
        ),
      ],
    );
  }

  /// The banks whose messages the import found, ticked; none when the inbox
  /// read has no answer yet or fails.
  List<Widget> _foundBanks(AppLocalizations l10n) {
    final seen = ref.watch(seenBankIdsProvider).value ?? const <String>{};
    final found = [
      for (final b in ref.watch(engineProvider).supportedBanks)
        if (seen.contains(b.id)) b.name,
    ];
    return [
      if (found.isNotEmpty) FirstRunLabel(l10n.banksFoundOnPhone),
      for (final name in found) FirstRunRow(icon: Icons.check, title: name),
    ];
  }

  Rings _failedRings(AppLocalizations l10n) => Rings(
    animate: ref.watch(ambientMotionProvider),
    size: FirstRunTokens.failedRings,
    center: const FirstRunDisc(
      icon: Icons.error_outline,
      diameter: FirstRunTokens.discAlert,
      tone: FirstRunTone.warn,
    ),
    satellites: [
      firstRunSatellite(
        FirstRunTokens.failedAngles[0],
        l10n.importFailedChipSaved,
        teal: true,
      ),
      firstRunSatellite(
        FirstRunTokens.failedAngles[1],
        l10n.importFailedChipRetry,
      ),
    ],
  );

  Rings _deniedRings(AppLocalizations l10n) => Rings(
    animate: ref.watch(ambientMotionProvider),
    size: FirstRunTokens.deniedRings,
    ringCount: RingTokens.minCount,
    center: const FirstRunDisc(
      icon: Icons.sms_outlined,
      diameter: FirstRunTokens.discSms,
      tone: FirstRunTone.muted,
    ),
    satellites: [
      firstRunSatellite(FirstRunTokens.pairAngles[0], l10n.importChipOff),
      firstRunSatellite(FirstRunTokens.pairAngles[1], l10n.importChipAndroid),
    ],
  );

  Rings _progressRings(
    AppLocalizations l10n,
    ImportProgress? progress,
    bool done,
  ) {
    final lit = done
        ? FirstRunTokens.importArcDots
        : (progress?.parsed ?? 0) % FirstRunTokens.importArcDots;
    return Rings(
      animate: ref.watch(ambientMotionProvider),
      size: FirstRunTokens.importRings,
      ringCount: RingTokens.minCount,
      center: Stack(
        alignment: Alignment.center,
        children: [
          DotArc(
            total: FirstRunTokens.importArcDots,
            lit: lit,
            teal: lit,
            radius: FirstRunTokens.importArcRadius,
          ),
          SizedBox(
            width: FirstRunTokens.importCenterWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DotDigits('${progress?.scanned ?? 0}'),
                  Text(
                    l10n.importMessagesRead,
                    style: Theme.of(context).textTheme.bodySmall,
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

class _Tiles extends StatelessWidget {
  const _Tiles(this.parsed, this.duplicates);

  final int parsed;
  final int duplicates;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _Tile('$parsed', l10n.importPaymentsFound)),
            const SizedBox(width: Space.s12),
            Expanded(child: _Tile('$duplicates', l10n.importAlreadySaved)),
          ],
        ),
      ),
    );
  }
}

/// A count and its label, both from the tile's leading edge (prototype
/// `.tile`).
class _Tile extends StatelessWidget {
  const _Tile(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FincyCard(
      radius: Radii.tile,
      padding: FincyCard.inset,
      child: Semantics(
        container: true,
        label: '$value $label',
        excludeSemantics: true,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: text.headlineMedium),
              Text(
                label,
                style: text.bodySmall!.copyWith(
                  color: context.fincyColors.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
