import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import 'pending_people.dart';
import 'person_view.dart';
import 'split_math.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';
import 'upi.dart';

/// Settle up, a full screen. Records a settlement (on the server for a Fincy
/// user, on this device for a person not on Fincy yet) and, when the user
/// owes, opens their UPI app with the amount filled in. Fincy never moves
/// money: the payment is completed in the UPI app.
class SettlePage extends ConsumerWidget {
  const SettlePage({super.key, required this.id, this.groupId});

  final String id;
  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final person = ref.watch(personViewProvider(id));
    final Widget body = person.when(
      loading: () => LoadingState(message: l10n.splitsLoading),
      error: (_, _) => ErrorState(
        title: l10n.splitsErrorTitle,
        message: l10n.splitsErrorMessage,
        actionLabel: l10n.splitsErrorRetry,
        onAction: () {
          ref
            ..invalidate(balancesProvider)
            ..invalidate(pendingPeopleProvider)
            ..invalidate(personViewProvider(id));
        },
      ),
      data: (view) => view == null
          ? EmptyState(
              icon: Icons.check_circle_outline,
              title: l10n.splitsNotFoundTitle,
              message: l10n.splitsNotFoundMessage,
            )
          : _Form(person: view, groupId: groupId),
    );
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(
            title: person.value == null
                ? l10n.splitsSettleUp
                : l10n.splitsSettleTitle(person.value!.name),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.person, required this.groupId});

  final PersonView person;
  final String? groupId;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.person.net == 0 ? '' : paiseToInput(widget.person.net.abs()),
  );
  final _upiId = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _upiId.dispose();
    super.dispose();
  }

  bool get _iOwe => widget.person.net < 0;

  /// Records the settlement, then goes back. [paid]: the user paid them.
  Future<void> _record(int paise, {required bool paid}) async {
    final person = widget.person;
    if (person.pending) {
      await ref.read(pendingPeopleProvider.notifier).addEntries([
        PendingEntry(
          memberId: person.id,
          paise: paid ? paise : -paise,
          note: null,
          at: ref.read(nowProvider),
        ),
      ]);
    } else {
      await ref
          .read(splitsRepositoryProvider)
          .settle(
            withUserId: person.id,
            paise: paise,
            paid: paid,
            groupId: widget.groupId,
          );
    }
    refreshSplits(ref);
    ref.invalidate(personViewProvider(person.id));
    if (mounted) leave(context);
  }

  Future<void> _submit({required bool paid, required bool openUpi}) async {
    final l10n = AppLocalizations.of(context);
    final paise = parsePaise(_amount.text);
    if (paise == null) {
      setState(() => _error = l10n.splitsAmountInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (openUpi) {
        final opened = await ref.read(urlOpenerProvider)(
          upiPayUri(
            paise: paise,
            payeeName: widget.person.name,
            note: l10n.splitsUpiNote,
            vpa: _upiId.text.trim(),
          ),
        );
        if (!opened) {
          if (mounted) {
            setState(() {
              _busy = false;
              _error = l10n.splitsNoUpiApp;
            });
          }
          return;
        }
      }
      await _record(paise, paid: paid);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.splitsSettleFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final person = widget.person;
    final net = person.net;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        Space.s8,
        Space.screen,
        FincyContentInset.of(context) + Space.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Rings(
              size: SplitsTokens.settleRings,
              ringCount: 2,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _iOwe ? l10n.splitsPaying : l10n.splitsReceiving,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  AmountText(
                    Paise(net.abs()),
                    sign: _iOwe ? AmountSign.none : AmountSign.income,
                    size: AmountSize.large,
                    alignment: Alignment.center,
                  ),
                ],
              ),
              satellites: [
                RingSatellite(
                  angle: 0,
                  child: PersonOrb(
                    id: person.id,
                    hue: person.hue,
                    size: SplitsTokens.ringOrb,
                  ),
                ),
                RingSatellite(
                  angle: SplitsTokens.settleMeAngle,
                  ring: 1,
                  child: PersonOrb(id: 'me', size: SplitsTokens.ringOrb),
                ),
              ],
            ),
          ),
          Text(
            net == 0
                ? l10n.splitsSettledWith(person.name)
                : _iOwe
                ? l10n.splitsYouOweAmount(
                    person.name,
                    formatRupees(Paise(-net)),
                  )
                : l10n.splitsOwesYouAmount(
                    person.name,
                    formatRupees(Paise(net)),
                  ),
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text3),
          ),
          const SizedBox(height: Space.s24),
          GlassPanel(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.splitsAmount,
                    prefixText: '₹ ',
                  ),
                ),
                if (_iOwe) ...[
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: _upiId,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: l10n.splitsUpiId),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: Space.s12),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: text.bodyMedium!.copyWith(color: colors.error),
              ),
            ),
          ],
          const SizedBox(height: Space.s16),
          if (_iOwe) ...[
            FincyButton(
              label: l10n.splitsPayUpi,
              icon: Icons.open_in_new_rounded,
              onPressed: _busy
                  ? null
                  : () => _submit(paid: true, openUpi: true),
            ),
            const SizedBox(height: Space.s12),
            FincyButton(
              label: l10n.splitsRecordPaid,
              kind: FincyButtonKind.secondary,
              onPressed: _busy
                  ? null
                  : () => _submit(paid: true, openUpi: false),
            ),
          ] else
            FincyButton(
              label: l10n.splitsRecordReceived,
              onPressed: _busy
                  ? null
                  : () => _submit(paid: false, openUpi: false),
            ),
        ],
      ),
    );
  }
}
