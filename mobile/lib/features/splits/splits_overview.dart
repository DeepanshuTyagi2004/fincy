import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import 'pending_people.dart';
import 'splits_models.dart';
import 'splits_widgets.dart';

/// One person on the Overview tab: their net with you and where it comes from.
class _Person {
  const _Person({
    required this.id,
    required this.name,
    required this.hue,
    required this.net,
    required this.lines,
  });

  final String id;
  final String name;
  final String? hue;
  final int net;
  final List<String> lines;
}

/// The Overview tab: one row per person (Fincy users and phone-only people),
/// largest amount first, each with its breakdown by group and one-to-one.
/// [breakdown] is null while the server part has not loaded or failed (#95:
/// never a stale figure); the phone-only people show regardless.
class SplitsOverview extends StatelessWidget {
  const SplitsOverview({
    super.key,
    required this.breakdown,
    required this.pending,
    required this.serverError,
    required this.showServerNotice,
    required this.onRetry,
  });

  /// False when the page already says the server part is missing.
  final bool showServerNotice;

  final List<BalanceBreakdown>? breakdown;
  final PendingState pending;
  final Object? serverError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    String signed(int paise) => formatRupees(
      Paise(paise),
      paise: paise % 100 != 0,
      sign: paise > 0 ? AmountSign.income : AmountSign.spend,
    );
    final people = <_Person>[
      for (final b in breakdown ?? const <BalanceBreakdown>[])
        _Person(
          id: b.userId,
          name: b.name,
          hue: b.orbHue,
          net: b.netPaise,
          lines: [
            for (final p in b.parts)
              l10n.splitsPartLine(
                p.groupId == null
                    ? l10n.splitsJustYouTwo
                    : p.groupName ?? l10n.splitsDeletedGroup,
                signed(p.netPaise),
              ),
          ],
        ),
      for (final m in pending.members)
        _Person(
          id: m.id,
          name: m.name,
          hue: null,
          net: pending.net(m.id),
          lines: [
            l10n.splitsPartLine(
              l10n.splitsOnlyOnPhone,
              signed(pending.net(m.id)),
            ),
          ],
        ),
    ]..sort((a, b) => b.net.abs().compareTo(a.net.abs()));

    final notice = breakdown != null || !showServerNotice
        ? null
        : serverError == null
        ? Text(
            l10n.splitsLoading,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          )
        : ServerPartNotice(error: serverError!, onRetry: onRetry);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null) ...[
          notice,
          if (people.isNotEmpty) const SizedBox(height: Space.s12),
        ],
        if (people.isNotEmpty)
          FincyCard(
            child: Column(
              children: separated([
                for (final p in people) _OverviewRow(person: p),
              ]),
            ),
          )
        else if (notice == null && showServerNotice)
          Text(
            l10n.splitsOverviewEmpty,
            style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
          ),
      ],
    );
  }
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow({required this.person});

  final _Person person;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final net = person.net;
    final sentence = net == 0
        ? l10n.splitsSettledWith(person.name)
        : net < 0
        ? l10n.splitsYouOweAmount(person.name, formatRupees(Paise(-net)))
        : l10n.splitsOwesYouAmount(person.name, formatRupees(Paise(net)));
    return Semantics(
      container: true,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.push(Routes.personOf(person.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LitTokens.padX,
                vertical: Space.s12,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: PersonOrb(
                      id: person.id,
                      hue: person.hue,
                      size: SplitsTokens.rowOrb,
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sentence, style: text.titleMedium),
                        for (final line in person.lines)
                          Text(
                            line,
                            style: text.bodySmall!.copyWith(
                              color: colors.text3,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
