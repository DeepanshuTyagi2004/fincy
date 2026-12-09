import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import 'pending_people.dart';
import 'person_view.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// One person: what is owed between them and the user, and a way to settle.
/// [groupId] is set when opened from a group, so settling nets in the group.
class PersonPage extends ConsumerWidget {
  const PersonPage({super.key, required this.id, this.groupId});

  final String id;
  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = (id: id, groupId: groupId);
    final person = ref.watch(personViewProvider(key));

    // A refresh shows loading, not the old net: a stale amount must not be
    // shown or prefilled into the settle form.
    final Widget body = person.when(
      skipLoadingOnRefresh: false,
      loading: () => LoadingState(message: l10n.splitsLoading),
      error: (e, _) => networkErrorStateFor(
        e,
        onRetry: () {
          ref
            ..invalidate(balancesProvider)
            ..invalidate(pendingPeopleProvider)
            ..invalidate(groupDetailProvider)
            ..invalidate(personViewProvider(key));
        },
        fallbackTitle: l10n.splitsErrorTitle,
        fallbackMessage: l10n.splitsErrorMessage,
      ),
      data: (view) => view == null
          ? EmptyState(
              icon: Icons.check_circle_outline,
              title: l10n.splitsNotFoundTitle,
              message: l10n.splitsNotFoundMessage,
            )
          : _Content(person: view, groupId: groupId),
    );

    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsBalanceTitle),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.person, required this.groupId});

  final PersonView person;
  final String? groupId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final net = person.net;
    final sentence = net > 0
        ? l10n.splitsOwesYouAmount(person.name, formatRupees(Paise(net)))
        : net < 0
        ? l10n.splitsYouOweAmount(person.name, formatRupees(Paise(-net)))
        : l10n.splitsSettledWith(person.name);

    return PinnedBody(
      actions: FincyButton(
        label: l10n.splitsSettleUp,
        onPressed: () =>
            context.push(Routes.settleOf(person.id, groupId: groupId)),
      ),
      hero: Center(
        child: Rings(
          size: SplitsTokens.settleRings,
          ringCount: 2,
          center: PersonOrb(
            id: person.id,
            hue: person.hue,
            size: SplitsTokens.personOrb,
          ),
          satellites: [
            RingSatellite(
              angle: SplitsTokens.personMeAngle,
              child: PersonOrb(id: 'me', size: SplitsTokens.chipRingOrb),
            ),
            if (net != 0)
              RingSatellite(
                angle: SplitsTokens.personChipAngle,
                child: Satellite(
                  label: balanceCaption(l10n, net),
                  value:
                      '${net > 0 ? '+' : '−'}${formatRupees(Paise(net.abs()))}',
                ),
              ),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Space.s16),
          Text(
            person.name,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          const SizedBox(height: Space.s4),
          Text(
            person.pending ? l10n.splitsPendingPhone(person.phone!) : sentence,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
          if (person.pending) ...[
            Text(
              sentence,
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          ],
          const SizedBox(height: Space.s12),
          Center(
            child: BalanceAmount(
              net,
              size: AmountSize.hero,
              alignment: Alignment.center,
            ),
          ),
          if (person.history.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            SectionHeader(title: l10n.splitsHistory),
            const SizedBox(height: Space.s12),
            FincyCard(
              child: Column(
                children: separated([
                  for (final e in person.history)
                    OrbRow(
                      leading: Icon(
                        e.paise > 0
                            ? Icons.call_made_rounded
                            : Icons.check_rounded,
                        color: colors.text2,
                      ),
                      title: e.note ?? l10n.splitsExpenseFallback,
                      subtitle: formatIstDate(e.at),
                      trailing: BalanceAmount(e.paise),
                    ),
                ]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
