import 'dart:math' show min;

import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'pending_people.dart';
import '../profile/profile_providers.dart';
import 'people_repository.dart';
import 'settle_payment_picker.dart';
import 'person_view.dart';
import 'split_date_row.dart';
import 'split_math.dart';
import 'split_save.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Longest note a settle-up takes (the server's limit).
const settleNoteMaxLength = 200;

/// Settle up, a full screen. Records a settlement the user made themselves (on
/// the server for a Fincy user, on this device for a person not on Fincy yet).
/// Fincy never starts or hands off a payment.
class SettlePage extends ConsumerWidget {
  const SettlePage({super.key, required this.id, this.groupId});

  final String id;
  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final key = (id: id, groupId: groupId);
    final person = ref.watch(personViewProvider(key));
    final shown = person.value?.named(l10n.splitsSomeone);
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
            ..invalidate(balanceBreakdownProvider)
            ..invalidate(pendingPeopleProvider)
            ..invalidate(groupDetailProvider)
            ..invalidate(peopleProvider)
            ..invalidate(personSplitsProvider)
            ..invalidate(personSettlementsProvider)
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
          : _Form(person: view.named(l10n.splitsSomeone), groupId: groupId),
    );
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(
            title: shown == null
                ? l10n.splitsSettleUp
                : l10n.splitsSettleTitle(firstName(shown.name)),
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
  final _note = TextEditingController();

  /// The day the money changed hands (IST calendar day): today, or the picked
  /// payment's day, or what the user chose.
  late DateTime _day = istDay(ref.read(nowProvider));
  bool _busy = false;
  String? _error;
  bool _notConnected = false;

  /// Sent with every try of this form: a retry never records a second one. The
  /// saver sends an earlier form's instead while that one has no answer.
  final _clientId = const Uuid().v4();

  /// The payment picked to settle with (#187); null for a typed amount.
  LedgerEntry? _payment;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _iOwe => widget.person.net < 0;

  /// Records the settlement, then goes back. [paid]: the user paid them.
  Future<void> _record(int paise, {required bool paid}) async {
    final person = widget.person;
    setState(() {
      _busy = true;
      _error = null;
      _notConnected = false;
    });
    try {
      await ref
          .read(splitSaverProvider)
          .settle(
            person,
            groupId: widget.groupId,
            paise: paise,
            paid: paid,
            day: _day,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            clientId: _clientId,
            txnId: _payment?.id,
          );
      if (mounted) leave(context);
    } on Object catch (e) {
      if (mounted && isAlreadySaved(e)) {
        // An earlier try got through. The fresh balance rebuilds this form,
        // so say it in a snack and show the history behind.
        showFincySnack(
          ScaffoldMessenger.of(context),
          AppLocalizations.of(context).splitsAlreadySaved,
        );
        refreshSplits(ref);
        leave(context);
      } else if (mounted) {
        setState(() {
          _busy = false;
          _notConnected = isNotConnected(e);
          final l10n = AppLocalizations.of(context);
          _error = _notConnected
              ? null
              : outOfGroupMessage(l10n, e) ?? l10n.splitsSettleFailed;
        });
      }
    }
  }

  int? _validAmount() {
    final l10n = AppLocalizations.of(context);
    final paise = parsePaise(_amount.text);
    if (paise == null) {
      setState(() => _error = l10n.splitsAmountInvalid);
      return null;
    }
    final payment = _payment;
    if (payment != null && paise > payment.paidAmount.value) {
      setState(
        () => _error = l10n.settleAmountOver(
          formatRupees(payment.paidAmount, paise: true),
        ),
      );
      return null;
    }
    return paise;
  }

  /// Picks [payment] (or clears the pick): the amount becomes the smaller of
  /// the payment and what is open with this person, and can be changed to use
  /// part of the payment (#188).
  void _pick(LedgerEntry? payment) {
    setState(() {
      _payment = payment;
      _error = null;
      // A payment brings its day; a typed amount starts again from today.
      _day = istDay(payment?.occurredAt ?? ref.read(nowProvider));
      if (payment != null) {
        final open = widget.person.net.abs();
        final paid = payment.paidAmount.value;
        _amount.text = paiseToInput(open == 0 ? paid : min(paid, open));
      }
    });
  }

  Future<void> _recordTapped({required bool paid}) async {
    final paise = _validAmount();
    if (paise != null) await _record(paise, paid: paid);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final person = widget.person;
    final net = person.net;
    final cancelsOut = person.cancelsOut;

    // The hero shows what is being recorded: the typed amount, live.
    final typed = parsePaise(_amount.text) ?? 0;
    // The hero on top; the room above the pinned amount stays below it.
    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The orb on the outer ring sticks out above the rings' box.
          const SizedBox(height: Space.s24),
          Center(
            child: Rings(
              size: SplitsTokens.settleRings,
              ringCount: 2,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cancelsOut
                        ? l10n.splitsNoMoney
                        : _iOwe
                        ? l10n.splitsPaying
                        : l10n.splitsReceiving,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  AmountText(
                    Paise(typed),
                    paise: typed % 100 != 0,
                    sign: _iOwe || typed == 0
                        ? AmountSign.none
                        : AmountSign.income,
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
                  child: PersonOrb(
                    id: 'me',
                    hue: ref.watch(profileProvider).value?.orbHue.name,
                    size: SplitsTokens.ringOrb,
                  ),
                ),
              ],
            ),
          ),
          // Clear of the node travelling on the outer ring.
          const SizedBox(height: Space.s16),
          Text(
            cancelsOut
                ? l10n.splitsCancelOut(person.name)
                : net == 0
                ? widget.groupId != null && !person.pending
                      ? l10n.splitsSettledInGroup(person.name)
                      : l10n.splitsSettledWith(person.name)
                : _iOwe
                ? l10n.splitsYouOweAmount(
                    person.name,
                    formatRupees(Paise(-net), paise: net % 100 != 0),
                  )
                : l10n.splitsOwesYouAmount(
                    person.name,
                    formatRupees(Paise(net), paise: net % 100 != 0),
                  ),
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text3),
          ),
          // Pending people have no server settle-up: nothing to link.
          if (!person.pending && !cancelsOut) ...[
            const SizedBox(height: Space.s24),
            SettlePaymentPicker(
              receiving: !_iOwe,
              personName: person.name,
              selected: _payment,
              onPick: _pick,
            ),
          ],
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // A person not on Fincy has no server settle-up: no day or note.
          if (!person.pending) ...[
            SplitDateRow(
              day: _day,
              today: istDay(ref.read(nowProvider)),
              paymentDay: _payment == null
                  ? null
                  : istDay(_payment!.occurredAt),
              onChanged: (day) => setState(() => _day = day),
            ),
            const SizedBox(height: Space.s12),
          ],
          FincyCard(
            padding: FincyCard.inset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!cancelsOut)
                  TextField(
                    key: const ValueKey('settle-amount'),
                    controller: _amount,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.splitsAmount,
                      prefixText: '₹ ',
                    ),
                  ),
                if (!person.pending)
                  TextField(
                    key: const ValueKey('settle-note-field'),
                    controller: _note,
                    maxLength: settleNoteMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.settleNote,
                      counterText: '',
                    ),
                  ),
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
          if (_notConnected) ...[
            const SizedBox(height: Space.s12),
            const NotConnectedNotice(),
          ],
          const SizedBox(height: Space.s16),
          if (cancelsOut)
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsMarkSettled,
              onPressed: _busy ? null : () => _record(0, paid: false),
            )
          else if (_iOwe)
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsRecordPaid,
              onPressed: _busy ? null : () => _recordTapped(paid: true),
            )
          else
            FincyButton(
              kind: FincyButtonKind.outline,
              label: l10n.splitsRecordReceived,
              onPressed: _busy ? null : () => _recordTapped(paid: false),
            ),
        ],
      ),
    );
  }
}
