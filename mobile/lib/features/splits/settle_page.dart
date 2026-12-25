import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/routes.dart';
import '../../app/api/api_exception.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/amount_calc.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/amount_pad.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_date_picker.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import '../../widgets/thread_meter.dart';
import '../shell/fincy_snack.dart';
import '../transaction/entry_display.dart';
import '../transaction/txn_tile.dart';
import 'pending_people.dart';
import 'people_repository.dart';
import 'person_view.dart';
import 'save_tries.dart';
import 'settle_parts.dart';
import 'split_math.dart' show maxSplitPaise, openPaise;
import 'settle_payment_picker.dart';
import 'settlement_link.dart';
import 'split_date_row.dart';
import 'split_save.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Longest note a settle-up takes (the server's limit).
const settleNoteMaxLength = 200;

/// Settle up, a full screen. Records a settlement the user made themselves (on
/// the server for a Fincy user, on this device for a person not on Fincy yet),
/// made of one or more parts: payments Fincy has (all or some of each), cash,
/// or one written down by hand (spec C). Fincy never starts or hands off a
/// payment, and which payments were used never leaves the phone.
class SettlePage extends ConsumerStatefulWidget {
  const SettlePage({super.key, required this.id, this.groupId});

  final String id;
  final String? groupId;

  @override
  ConsumerState<SettlePage> createState() => _SettlePageState();
}

class _SettlePageState extends ConsumerState<SettlePage> {
  /// The person the form was built on. Once it is up it stays up: a refresh,
  /// or a failed one, must not throw away what was typed.
  PersonView? _held;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = widget.id;
    final groupId = widget.groupId;
    final key = (id: id, groupId: groupId);
    final person = ref.watch(personViewProvider(key));
    // Only a fresh answer: a stale amount must not be shown or prefilled.
    if (!person.isLoading && !person.hasError && person.hasValue) {
      final view = person.value;
      // Gone from the balances: nothing is owed any more.
      _held = view?.named(l10n.splitsSomeone) ?? _held?.settled();
    }
    final held = _held;
    final Widget body = held != null
        ? _Flow(person: held, groupId: groupId)
        : person.when(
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
            // A view would be held above.
            data: (_) => EmptyState(
              icon: Icons.check_circle_outline,
              title: l10n.splitsNotFoundTitle,
              message: l10n.splitsNotFoundMessage,
            ),
          );
    return FincyScaffold(
      body: Morph(
        fill: true,
        child: KeyedSubtree(
          key: ValueKey((held == null, body.runtimeType)),
          child: held == null
              ? Column(
                  children: [
                    SplitsHeader(title: l10n.splitsSettleUp),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
      ),
    );
  }
}

/// The steps of a settle-up, as they stack.
enum _Step { amount, how, parts, part, other, extra, confirm }

/// What to do with money above what is due.
enum _Over { carry, trim, other }

String _money(int paise) => formatRupees(Paise(paise));

class _Flow extends ConsumerStatefulWidget {
  const _Flow({required this.person, required this.groupId});

  final PersonView person;
  final String? groupId;

  @override
  ConsumerState<_Flow> createState() => _FlowState();
}

class _FlowState extends ConsumerState<_Flow> {
  /// The server's limit; a person not on Fincy is kept on this phone only.
  late final int _maxPaise = widget.person.pending
      ? maxAmountPaise
      : maxSplitPaise;
  late AmountCalc _calc = AmountCalc(
    initialPaise: widget.person.net.abs(),
    maxPaise: _maxPaise,
  );
  final _note = TextEditingController();
  final _why = TextEditingController();
  final List<_Step> _steps = [_Step.amount];

  /// What is being settled, as typed on the first step.
  int _target = 0;
  List<SettlePart> _parts = [];

  /// The part the Cash way filled with the whole amount.
  SettlePart? _wholeCash;
  _Over? _over;

  /// Money already cut from the parts when the balance moved, and why.
  ({int paise, _Over over})? _cutOff;

  /// The part on the edit step: its index in [_parts], or null for a new one.
  int? _editing;
  SettlePart? _draft;
  late AmountCalc _partCalc = AmountCalc();

  /// The day chosen by hand; null follows the latest payment, else today.
  DateTime? _day;

  /// The day of a record sent with no answer yet; a retry says the same one.
  DateTime? _sentDay;
  bool _busy = false;
  String? _error;
  bool _notConnected = false;

  /// Sent with every try of this form: a retry never records a second one. The
  /// saver sends an earlier form's instead while that one has no answer.
  final _clientId = const Uuid().v4();

  /// The balance moved while the form was open.
  bool _netChanged = false;

  @override
  void didUpdateWidget(_Flow old) {
    super.didUpdateWidget(old);
    final was = old.person.net;
    final now = _person.net;
    // Recording changes it too: the page is leaving then.
    if (_busy || (was == now && old.person.cancelsOut == _person.cancelsOut)) {
      return;
    }
    _netChanged = true;
    // A settle-up sent with no answer is retried as it was sent.
    if (_sentDue != null) return;
    _followBalance(was, _dueAt(was));
  }

  /// Fits the form to a balance that was [was] when it was last read.
  void _followBalance(int was, int dueWas) {
    final now = _person.net;
    // What to do with an extra was chosen against the old balance.
    final over = _over;
    // The amount on the confirm step never changes by itself: what was chosen
    // to be left out leaves the parts before the choice is asked again.
    if (_steps.contains(_Step.confirm) &&
        (over == _Over.trim || over == _Over.other) &&
        _sum > dueWas) {
      _cutOff = (paise: (_cutOff?.paise ?? 0) + _sum - dueWas, over: over!);
      _parts = trimParts(_parts, dueWas);
    }
    _over = null;
    if (_steps.length == 1) {
      if (_calc.paise == (was == 0 ? null : was.abs())) {
        _calc = AmountCalc(initialPaise: now.abs(), maxPaise: _maxPaise);
      }
    } else {
      // The extra step is put back only where there is still one to ask about.
      final asked = _steps.last == _Step.extra || _steps.last == _Step.confirm;
      _steps.remove(_Step.extra);
      if (asked && _overDue) {
        if (_steps.last == _Step.confirm) _steps.removeLast();
        _steps.add(_Step.extra);
      }
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _why.dispose();
    super.dispose();
  }

  PersonView get _person => widget.person;

  /// Who pays whom: the balance's on the amount step, then what was entered
  /// there. It is never turned round under the user.
  bool _paid = false;

  /// What was owed when a record was sent that has no answer yet.
  int? _sentDue;

  bool get _iOwe =>
      _steps.length > 1 || _sentDue != null ? _paid : _person.net < 0;
  String get _first => firstName(_person.name);
  int get _sum => partsTotal(_parts);

  /// What is owed the way being recorded.
  int get _owed => _iOwe ? -_person.net : _person.net;

  /// What is owed; with nothing owed that way, what is being recorded.
  int get _due => _sentDue ?? _dueAt(_person.net);

  /// [_due] with the balance at [net].
  int _dueAt(int net) {
    final owed = _iOwe ? -net : net;
    return owed > 0 ? owed : _target;
  }

  /// What was paid above what is being recorded, and the choice about it.
  int get _outside =>
      (_cutOff?.paise ?? 0) +
      (_overDue && (_over == _Over.trim || _over == _Over.other)
          ? _sum - _due
          : 0);

  bool _leftOut(_Over how) =>
      _cutOff?.over == how || (_overDue && _over == how);

  /// More than is owed, by enough to read as an amount (#257).
  bool get _overDue => openPaise(_sum - _due) > 0;

  /// The parts that count: an extra that is not carried is cut from the last.
  List<SettlePart> get _counted =>
      _overDue && (_over == _Over.trim || _over == _Over.other)
      ? trimParts(_parts, _due)
      : _parts;

  int get _countedTotal => partsTotal(_counted);

  DateTime get _date {
    if (_sentDay ?? _day case final day?) return day;
    final days = [
      for (final p in _counted)
        if (p.payment case final payment?) istDay(payment.occurredAt),
    ]..sort();
    return days.isEmpty ? istDay(ref.read(nowProvider)) : days.last;
  }

  void _go(_Step step) {
    // An undo offer belongs to the step it was made on, and would cover the
    // next step's button.
    hideFincySnacks(ScaffoldMessenger.of(context));
    setState(() {
      _error = null;
      _steps.add(step);
    });
  }

  void _back() {
    if (_steps.length == 1) return leave(context);
    setState(() {
      _error = null;
      _steps.removeLast();
    });
  }

  /// Returns to the parts, adding the step when it is not on the way.
  void _toParts() => setState(() {
    _error = null;
    final at = _steps.indexOf(_Step.parts);
    if (at < 0) {
      _steps
        ..removeRange(_steps.length > 2 ? 2 : _steps.length, _steps.length)
        ..add(_Step.parts);
    } else {
      _steps.removeRange(at + 1, _steps.length);
    }
  });

  void _changed() {
    _over = null;
    _cutOff = null;
    _release();
  }

  /// Forgets what a record with no answer was sent with.
  void _release() {
    _sentDue = null;
    _sentDay = null;
  }

  /// Leaves the amount step for [paise], keeping which way it was entered.
  void _enter(int paise) {
    final paid = _iOwe;
    if (paise != _target || paid != _paid) {
      _parts = [];
      _changed();
    }
    _target = paise;
    _paid = paid;
  }

  Future<void> _pickPayments() async {
    final picked = await showSettlePaymentPicker(
      context,
      receiving: !_iOwe,
      personName: _person.name,
      target: _target,
      otherParts: partsTotal([
        for (final p in _parts)
          if (p.payment == null) p,
      ]),
      picked: {
        for (final p in _parts)
          if (p.payment case final payment?) payment.id,
      },
      amounts: {
        for (final MapEntry(:key, :value) in paymentParts(_parts).entries)
          key: value.value,
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _parts = takePayments(
        [
          for (final p in _parts)
            if (p.payment == null || picked.kept.contains(p.payment!.id)) p,
        ],
        picked.chosen,
        target: _target,
      );
      _changed();
    });
    if (_parts.isNotEmpty) _toParts();
  }

  void _editPart(SettlePart part, int? index) {
    _editing = index;
    _draft = part;
    final payment = part.payment;
    _partCalc = AmountCalc(
      initialPaise: part.paise,
      maxPaise: payment == null ? maxSplitPaise : settleLeftPaise(payment),
    );
    _go(_Step.part);
  }

  /// A new part that is not a payment. Cash is one part: it is edited.
  void _addPart(PartKind kind) {
    final cash = kind == PartKind.cash
        ? _parts.indexWhere((p) => p.kind == PartKind.cash)
        : -1;
    _toParts();
    if (cash >= 0) return _editPart(_parts[cash], cash);
    final rest = _target - _sum;
    _editPart(SettlePart(kind, rest > 0 ? rest : 0), null);
  }

  void _savePart() {
    final paise = _partCalc.paise;
    if (paise == null) return;
    setState(() {
      final part = _draft!.withPaise(paise);
      final index = _editing;
      if (index == null) {
        _parts = [..._parts, part];
      } else {
        _parts = [..._parts]..[index] = part;
      }
      _changed();
      _steps.removeLast();
    });
  }

  void _removePart(int index) {
    final l10n = AppLocalizations.of(context);
    final before = _parts;
    final after = [..._parts]..removeAt(index);
    setState(() {
      _parts = after;
      _changed();
    });
    showFincySnack(
      ScaffoldMessenger.of(context),
      l10n.settlePartRemoved,
      actionLabel: l10n.settleUndo,
      onAction: () {
        if (mounted && identical(_parts, after)) {
          setState(() {
            _parts = before;
            _changed();
          });
        }
      },
    );
  }

  /// A part's amount (tap to change it) and its remove button.
  Widget _partEnd(AppLocalizations l10n, int i, SettlePart p) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: TextButton(
          key: ValueKey('settle-part-amount-$i'),
          onPressed: () => _editPart(p, i),
          child: Text(
            _money(p.paise),
            semanticsLabel: l10n.settleChangeAmount(_money(p.paise)),
          ),
        ),
      ),
      IconButton(
        key: ValueKey('settle-part-remove-$i'),
        tooltip: l10n.settleRemovePart,
        icon: const Icon(Icons.close_rounded),
        onPressed: () => _removePart(i),
      ),
    ],
  );

  /// What the others see: the user's note, then what was not a payment and,
  /// when the extra was for something else, what for. Never anything about a
  /// payment.
  String? _noteToSend(AppLocalizations l10n) {
    // The phone's own lines are never cut: the user's words give way.
    final said = [
      for (final p in _counted)
        if (p.kind == PartKind.cash)
          l10n.settleCashNote(_money(p.paise))
        else if (p.kind == PartKind.upi)
          l10n.settleUpiNote(_money(p.paise))
        else if (p.kind == PartKind.bank)
          l10n.settleBankNote(_money(p.paise)),
      if (_leftOut(_Over.other) && _why.text.trim().isNotEmpty)
        l10n.settleRestNote(_money(_outside), _why.text.trim()),
    ].join(' · ');
    final typed = _note.text.trim();
    final room = settleNoteMaxLength - (said.isEmpty ? 0 : said.length + 3);
    final note = [
      _cut(typed, room),
      said,
    ].where((s) => s.isNotEmpty).join(' · ');
    return note.isEmpty ? null : _cut(note, settleNoteMaxLength);
  }

  /// [text] cut to [max] as the server counts it (UTF-16 units), never inside
  /// a character.
  static String _cut(String text, int max) {
    final out = StringBuffer();
    for (final c in text.characters) {
      if (out.length + c.length > max) break;
      out.write(c);
    }
    return out.toString().trimRight();
  }

  /// Records the settlement, then goes back with an undo.
  Future<void> _record(
    int paise, {
    required bool paid,
    List<SettlePart> parts = const [],
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final person = _person;
    final groupId = widget.groupId;
    final net = person.net;
    // Several payments, the extra carried, can pass the limit together.
    if (paise > _maxPaise) {
      return setState(
        () => _error = l10n.splitsAmountTooLarge(_money(maxSplitPaise)),
      );
    }
    // Fixed now, so a retry says the same. A cancel-out has no amount to hold.
    if (paise > 0 && !person.pending) {
      _sentDue = _due;
      _sentDay = _date;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notConnected = false;
    });
    try {
      final saved = await ref
          .read(splitSaverProvider)
          .settle(
            person,
            groupId: groupId,
            paise: paise,
            paid: paid,
            day: _date,
            note: person.pending ? null : _noteToSend(l10n),
            clientId: _clientId,
            parts: paymentParts(parts),
          );
      if (saved != null && !saved.deleted) {
        showFincySnack(
          messenger,
          l10n.settledWith(_first),
          actionLabel: l10n.settleUndo,
          onAction: () => _undo(container, messenger, l10n, saved, (
            id: person.id,
            groupId: groupId,
          )),
        );
      }
      if (mounted) leave(context);
    } on Object catch (e) {
      if (mounted && (isAlreadySaved(e) || e is AlreadySettled)) {
        // An earlier try got through. The fresh balance rebuilds this form,
        // so say it in a snack and show the history behind.
        showFincySnack(
          messenger,
          e is AlreadySettled && !e.linked
              ? l10n.settleNotLinked
              : l10n.splitsAlreadySaved,
        );
        refreshSplits(ref);
        leave(context);
      } else if (mounted) {
        setState(() {
          _busy = false;
          if (_person.net != net) _netChanged = true;
          // Refused: nothing is saved, so the balance speaks again.
          if (e is ApiException && answersClientId(e)) {
            final held = _due;
            _release();
            if (_person.net != net || held != _due) _followBalance(net, held);
          }
          _notConnected = isNotConnected(e);
          _error = _notConnected
              ? null
              : outOfGroupMessage(l10n, e) ?? l10n.splitsSettleFailed;
        });
      }
    }
  }

  /// Takes the settle-up back: deleted on the server, its payments freed here.
  /// Runs after the page has gone, so it holds no `ref`.
  static Future<void> _undo(
    ProviderContainer container,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
    Settlement saved,
    PersonKey person,
  ) async {
    try {
      await deleteSettlementLinked(
        container.read(splitsRepositoryProvider),
        container.read(engineProvider),
        saved,
      );
    } on Object {
      showFincySnack(messenger, l10n.settleUndoFailed);
      return;
    }
    invalidateSplitsData(container.invalidate);
    container.invalidate(personViewProvider(person));
    showFincySnack(messenger, l10n.settleUndone);
  }

  String _changedLine(AppLocalizations l10n) {
    if (_person.cancelsOut) return l10n.settleChangedCancelOut;
    final net = _person.net;
    if (net == 0) return l10n.settleChangedSquare;
    final amount = _money(net.abs());
    return net > 0
        ? l10n.settleChangedTheyOwe(_first, amount)
        : l10n.settleChangedYouOwe(_first, amount);
  }

  /// What is still open after [paid], in the direction of this settle-up. From
  /// the real balance: with nothing owed, any payment leaves one owing.
  int _leftAfter(int paid) => openPaise(_owed - paid);

  /// What the balance reads after this settle-up.
  String _after(AppLocalizations l10n, int left) {
    if (left == 0) return l10n.settleAllSquare;
    final amount = _money(left.abs());
    final theyOwe = _iOwe ? left < 0 : left > 0;
    if (left > 0) {
      return theyOwe
          ? l10n.settleTheyStillOwe(_first, amount)
          : l10n.settleYouStillOwe(_first, amount);
    }
    return theyOwe
        ? l10n.settleTheyNowOwe(_first, amount)
        : l10n.settleYouNowOwe(_first, amount);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final step = _steps.last;
    final title = switch (step) {
      _Step.amount || _Step.how => l10n.splitsSettleUp,
      _Step.parts =>
        _iOwe ? l10n.settleYouPaidThem(_first) : l10n.settleTheyPaidYou(_first),
      _Step.part => switch (_draft!.kind) {
        PartKind.payment => l10n.settlePartTitle,
        PartKind.cash => l10n.settleCashTitle,
        PartKind.upi => l10n.settleHandTitle(l10n.settleUpiName),
        PartKind.bank => l10n.settleHandTitle(l10n.settleBankName),
      },
      _Step.other => l10n.settleOtherTitle,
      _Step.extra => l10n.settleExtraTitle,
      _Step.confirm => l10n.settleConfirmTitle,
    };
    final (body, actions) = switch (step) {
      _Step.amount => _amountStep(l10n),
      _Step.how => _howStep(l10n),
      _Step.parts => _partsStep(l10n),
      _Step.part => _partStep(l10n),
      _Step.other => _otherStep(l10n),
      _Step.extra => _extraStep(l10n),
      _Step.confirm => _confirmStep(l10n),
    };
    final colors = context.fincyColors;
    return PopScope(
      canPop: _steps.length == 1,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Column(
        children: [
          FincyScreenHeader(
            title: title,
            oneLine: true,
            backKey: const ValueKey('splits-back'),
            onBack: _back,
          ),
          Expanded(
            child: Morph(
              fill: true,
              child: PinnedBody(
                key: ValueKey(step),
                body: body,
                actions: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Reveal(
                      child: !_netChanged
                          ? null
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  liveRegion: true,
                                  child: Text(_changedLine(l10n), style: _soft),
                                ),
                                const SizedBox(height: Space.s12),
                              ],
                            ),
                    ),
                    Reveal(
                      child: _error == null
                          ? null
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    _error!,
                                    style: FincyType.p.copyWith(
                                      color: colors.danger,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.s12),
                              ],
                            ),
                    ),
                    Reveal(
                      child: !_notConnected
                          ? null
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const NotConnectedNotice(),
                                const SizedBox(height: Space.s12),
                              ],
                            ),
                    ),
                    ...actions,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  TextStyle get _soft => FincyType.p.copyWith(color: context.fincyColors.soft);
  TextStyle get _small => FincyType.s.copyWith(color: context.fincyColors.soft);

  (Widget, List<Widget>) _amountStep(AppLocalizations l10n) {
    final person = _person;
    final net = person.net;
    // A record with no answer is offered again, whatever the balance says now.
    final cancelsOut = person.cancelsOut && _sentDue == null;
    final paise = _calc.paise;
    final String state;
    if (cancelsOut) {
      state = l10n.splitsCancelOut(person.name);
    } else if (net == 0) {
      state = widget.groupId != null && !person.pending
          ? l10n.splitsSettledInGroup(person.name)
          : l10n.splitsSettledWith(person.name);
    } else if (paise != null && openPaise(net.abs() - paise) > 0) {
      state = l10n.settleStaysOpen(
        _money(net.abs()),
        _money(net.abs() - paise),
      );
    } else if (paise != null && openPaise(paise - net.abs()) > 0) {
      state = l10n.settleOverDue(_money(paise - net.abs()), _money(net.abs()));
    } else if (_iOwe) {
      state = l10n.settleYouOweSettles(_money(-net));
    } else {
      state = l10n.settleOwesSettles(_first, _money(net));
    }
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PersonOrb(
                id: person.id,
                name: person.name,
                size: SplitsTokens.chipOrb + Space.s12,
              ),
              const SizedBox(width: Space.s8),
              Flexible(child: Text(person.name, style: FincyType.body)),
            ],
          ),
        ),
        const SizedBox(height: Space.s24),
        Text(
          cancelsOut
              ? l10n.splitsNoMoney
              : _iOwe
              ? l10n.settleYouPaidThem(_first)
              : l10n.settleTheyPaidYou(_first),
          textAlign: TextAlign.center,
          style: _soft,
        ),
        const SizedBox(height: Space.s16),
        if (!cancelsOut) AmountReadout(calc: _calc),
        const SizedBox(height: Space.s12),
        MorphSize(
          child: Text(state, textAlign: TextAlign.center, style: _small),
        ),
        if (!cancelsOut) ...[
          const SizedBox(height: Space.s24),
          AmountPad(
            onKey: (key) => setState(() {
              _calc = _calc.press(key);
              _release();
            }),
          ),
        ],
      ],
    );
    final VoidCallback? next;
    final String label;
    if (cancelsOut) {
      label = l10n.splitsMarkSettled;
      next = _busy ? null : () => _record(0, paid: false);
    } else if (person.pending) {
      // Not on Fincy: no payments to link, no day or note to send.
      label = _iOwe ? l10n.splitsRecordPaid : l10n.splitsRecordReceived;
      next = _busy || paise == null ? null : () => _record(paise, paid: _iOwe);
    } else {
      label = l10n.settleNext;
      next = paise == null
          ? null
          : () {
              _enter(paise);
              _go(_Step.how);
            };
    }
    // The whole balance: recorded in one tap, the steps only on asking.
    final quick =
        !cancelsOut && !person.pending && paise == (_sentDue ?? net.abs());
    return (
      body,
      [
        Morph(
          child: KeyedSubtree(
            key: ValueKey(quick),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (quick) ...[
                  FincyButton(
                    key: const ValueKey('settle-quick'),
                    label: _iOwe
                        ? l10n.splitsRecordPaid
                        : l10n.splitsRecordReceived,
                    onPressed: _busy
                        ? null
                        : () {
                            final paid = _iOwe;
                            _parts = [];
                            _over = null;
                            _cutOff = null;
                            _target = paise!;
                            _paid = paid;
                            _record(paise, paid: paid);
                          },
                  ),
                  FincyButton(
                    key: const ValueKey('settle-next'),
                    kind: FincyButtonKind.text,
                    label: l10n.settleSeveral,
                    onPressed: _busy ? null : next,
                  ),
                ] else
                  FincyButton(
                    key: const ValueKey('settle-next'),
                    label: label,
                    onPressed: next,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _way(
    Key key,
    IconData icon,
    String title,
    String sub,
    VoidCallback onTap,
  ) => ListRow(
    key: key,
    icon: icon,
    title: title,
    subtitle: sub,
    chevron: true,
    onTap: onTap,
  );

  (Widget, List<Widget>) _howStep(AppLocalizations l10n) => (
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _iOwe
              ? l10n.settleHowTo(_money(_target), _first)
              : l10n.settleHowFrom(_money(_target), _first),
          style: _soft,
        ),
        const SizedBox(height: Space.s12),
        Text(
          _iOwe ? l10n.settleHowPaid : l10n.settleHowReceived,
          style: FincyType.say34,
        ),
        const SizedBox(height: Space.s24),
        _way(
          const ValueKey('settle-how-cash'),
          Icons.account_balance_wallet_outlined,
          l10n.settleCash,
          l10n.settleCashSub,
          () {
            _parts = [_wholeCash = SettlePart(PartKind.cash, _target)];
            _changed();
            _go(_Step.parts);
          },
        ),
        _way(
          const ValueKey('settle-how-bank'),
          Icons.link_rounded,
          l10n.settleByBank,
          l10n.settleByBankSub,
          () {
            // By bank means no hand-added money, such as a Cash choice
            // the user came back from.
            _parts = [
              for (final p in _parts)
                if (p.payment != null) p,
            ];
            _pickPayments();
          },
        ),
        _way(
          const ValueKey('settle-how-mix'),
          Icons.call_split_rounded,
          l10n.settleMix,
          l10n.settleMixSub,
          () {
            _parts = [
              for (final p in _parts)
                if (!identical(p, _wholeCash)) p,
            ];
            _go(_Step.parts);
          },
        ),
      ],
    ),
    const [],
  );

  String _partTitle(AppLocalizations l10n, SettlePart p) => switch (p.kind) {
    PartKind.payment =>
      '${p.payment!.payeeLabelText(l10n)}, '
          '${splitDateText(l10n, istDay(p.payment!.occurredAt), istDay(ref.read(nowProvider)))}',
    PartKind.cash => l10n.settleCashPart,
    PartKind.upi => l10n.settleUpiPart,
    PartKind.bank => l10n.settleBankPart,
  };

  String _partSub(AppLocalizations l10n, SettlePart p) {
    final payment = p.payment;
    if (payment == null) {
      return p.kind == PartKind.cash
          ? l10n.settleCashSubPart
          : l10n.settleHandSubPart;
    }
    final paid = payment.paidAmount.value;
    final used = paid - settleLeftPaise(payment);
    if (used > 0) return l10n.settlePartUsed(_money(paid), _money(used));
    return p.paise < paid
        ? l10n.settlePartOf(_money(paid))
        : l10n.settlePartAll;
  }

  (Widget, List<Widget>) _partsStep(AppLocalizations l10n) {
    final sum = _sum;
    final short = openPaise(_target - sum);
    final over = openPaise(sum - _due);
    final String state;
    if (_parts.isEmpty) {
      state = l10n.settleNothingAdded;
    } else if (over > 0) {
      state = _iOwe
          ? l10n.settleMoreThanOwedYou(_money(over))
          : l10n.settleMoreThanOwedThem(_money(over), _first);
    } else if (short > 0) {
      state = l10n.settleNotCovered(
        _money(short),
        _money(_target),
        _money(sum),
      );
    } else {
      state = over == 0
          ? l10n.settleExactly
          : l10n.settleAfter(_after(l10n, _leftAfter(sum)));
    }
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MorphSize(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, p) in _parts.indexed)
                ListRow(
                  key: ValueKey('settle-part-$i'),
                  leading: p.payment == null
                      ? FincyAppTile.icon(
                          p.kind == PartKind.cash
                              ? Icons.account_balance_wallet_outlined
                              : Icons.edit_outlined,
                        )
                      : TxnTile(entry: p.payment!),
                  title: _partTitle(l10n, p),
                  subtitle: _partSub(l10n, p),
                  onTap: p.payment == null
                      ? null
                      : () => context.push(Routes.txn(p.payment!.id)),
                  keepChildSemantics: true,
                  // At large text the figure takes its own line, never broken.
                  trailing: stackButtons(context) ? null : _partEnd(l10n, i, p),
                  footer: stackButtons(context) ? _partEnd(l10n, i, p) : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        ButtonPair(
          secondary: FincyButton(
            kind: FincyButtonKind.secondary,
            label: l10n.settleAddCash,
            onPressed: () => _addPart(PartKind.cash),
          ),
          primary: FincyButton(
            kind: FincyButtonKind.secondary,
            label: l10n.settleAddPayment,
            onPressed: _pickPayments,
          ),
        ),
        const SizedBox(height: Space.s8),
        ListRow(
          key: const ValueKey('settle-add-other'),
          icon: Icons.edit_outlined,
          title: l10n.settleAddOther,
          subtitle: l10n.settleAddOtherSub,
          chevron: true,
          onTap: () => _go(_Step.other),
        ),
      ],
    );
    return (
      body,
      [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: Space.s12,
          children: [
            Text(
              '${_money(sum)} ${l10n.settleInParts(_parts.length)}',
              key: const ValueKey('settle-parts-total'),
              style: FincyType.heading,
            ),
            Text(l10n.settleDue(_money(_due)), style: _small),
          ],
        ),
        const SizedBox(height: Space.s8),
        ThreadMeter(value: _due == 0 ? 0 : sum / _due),
        const SizedBox(height: Space.s8),
        Semantics(liveRegion: true, child: Text(state, style: _small)),
        Reveal(
          child: !(short > 0 && over <= 0 && _parts.isNotEmpty)
              ? null
              : FincyButton(
                  kind: FincyButtonKind.text,
                  label: l10n.settleRestAsCash(_money(short)),
                  onPressed: () => setState(() {
                    final cash = _parts.indexWhere(
                      (p) => p.kind == PartKind.cash,
                    );
                    _parts = cash < 0
                        ? [..._parts, SettlePart(PartKind.cash, short)]
                        : ([..._parts]
                            ..[cash] = _parts[cash].withPaise(
                              _parts[cash].paise + short,
                            ));
                    _changed();
                  }),
                ),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('settle-next'),
          label: l10n.settleNext,
          onPressed: sum == 0
              ? null
              : () => _go(_overDue ? _Step.extra : _Step.confirm),
        ),
      ],
    );
  }

  (Widget, List<Widget>) _partStep(AppLocalizations l10n) {
    final part = _draft!;
    final payment = part.payment;
    final index = _editing;
    final left = payment == null ? null : settleLeftPaise(payment);
    final others = _sum - (index == null ? 0 : _parts[index].paise);
    final need = _target - others;
    final paise = _partCalc.paise;
    Widget fill(Key key, String label, int value) => FincyChip(
      key: key,
      label: label,
      onTap: () => setState(
        () => _partCalc = AmountCalc(
          initialPaise: value,
          maxPaise: _partCalc.maxPaise,
        ),
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          payment != null
              ? _partTitle(l10n, part)
              : _iOwe
              ? l10n.settleHowTo(_money(_target), _first)
              : l10n.settleHowFrom(_money(_target), _first),
          textAlign: TextAlign.center,
          style: _soft,
        ),
        const SizedBox(height: Space.s16),
        AmountReadout(calc: _partCalc),
        Reveal(
          child: !(left != null && paise != null && paise < left)
              ? null
              : Text(
                  l10n.settleNotUsed(_money(left - paise)),
                  textAlign: TextAlign.center,
                  style: _small,
                ),
        ),
        const SizedBox(height: Space.s12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s8,
          children: [
            if (need > 0 && (left == null || need < left))
              fill(
                const ValueKey('settle-fill-rest'),
                l10n.settleTheRest(_money(need)),
                need,
              ),
            if (left != null)
              fill(
                const ValueKey('settle-fill-all'),
                l10n.settleAllOf(_money(left)),
                left,
              ),
          ],
        ),
        const SizedBox(height: Space.s12),
        AmountPad(
          onKey: (key) => setState(() => _partCalc = _partCalc.press(key)),
        ),
      ],
    );
    return (
      body,
      [
        FincyButton(
          key: const ValueKey('settle-part-save'),
          label: l10n.settleSave,
          onPressed: paise == null ? null : _savePart,
        ),
      ],
    );
  }

  (Widget, List<Widget>) _otherStep(AppLocalizations l10n) => (
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _way(
          const ValueKey('settle-other-cash'),
          Icons.account_balance_wallet_outlined,
          l10n.settleCash,
          l10n.settleCashSub,
          () {
            _steps.removeLast();
            _addPart(PartKind.cash);
          },
        ),
        _way(
          const ValueKey('settle-other-upi'),
          Icons.smartphone_rounded,
          l10n.settleUpiName,
          l10n.settleHandSubPart,
          () {
            _steps.removeLast();
            _addPart(PartKind.upi);
          },
        ),
        _way(
          const ValueKey('settle-other-bank'),
          Icons.account_balance_outlined,
          l10n.settleBankName,
          l10n.settleHandSubPart,
          () {
            _steps.removeLast();
            _addPart(PartKind.bank);
          },
        ),
        const SizedBox(height: Space.s16),
        Text(l10n.settleOtherNote, style: _small),
      ],
    ),
    const [],
  );

  (Widget, List<Widget>) _extraStep(AppLocalizations l10n) {
    final extra = _sum - _due;
    Widget choice(_Over value, String title, String sub) => ListRow(
      key: ValueKey('settle-over-${value.name}'),
      title: title,
      titleMaxLines: 2,
      subtitle: sub,
      selected: _over == value,
      keepChildSemantics: true,
      onTap: () => setState(() => _over = value),
      trailing: FincyCheck(
        value: _over == value,
        radio: true,
        label: title,
        onChanged: (_) => setState(() => _over = value),
      ),
    );
    return (
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PosterText(
            _iOwe
                ? l10n.settleExtraYou(_money(extra))
                : l10n.settleExtraThem(_money(extra), _first),
            style: FincyType.say26,
          ),
          const SizedBox(height: Space.s24),
          choice(
            _Over.carry,
            _after(l10n, _leftAfter(_sum)),
            l10n.settleCarrySub,
          ),
          choice(_Over.trim, l10n.settleTrim(_money(_due)), l10n.settleTrimSub),
          choice(
            _Over.other,
            l10n.settleElse,
            l10n.settleElseSub(_money(_due)),
          ),
          Reveal(
            child: _over != _Over.other
                ? null
                : TextField(
                    key: const ValueKey('settle-why'),
                    controller: _why,
                    maxLength: settleNoteMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.settleElseField,
                      counterText: '',
                    ),
                  ),
          ),
        ],
      ),
      [
        FincyButton(
          key: const ValueKey('settle-next'),
          label: l10n.settleNext,
          onPressed: _over == null ? null : () => _go(_Step.confirm),
        ),
      ],
    );
  }

  (Widget, List<Widget>) _confirmStep(AppLocalizations l10n) {
    final counted = _counted;
    final total = _countedTotal;
    final today = istDay(ref.read(nowProvider));
    final payment = counted.where((p) => p.payment != null).firstOrNull;
    // A sum stays on one line, shrunk to fit; words may wrap. At large text
    // the value goes under its label.
    Widget line(String label, String value, {bool sum = false}) {
      final text = Text(
        value,
        textAlign: TextAlign.end,
        maxLines: sum ? 1 : null,
        style: FincyType.body,
      );
      final shown = sum ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s8),
        child: stackButtons(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(label, style: _soft),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: shown,
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: Text(label, style: _soft)),
                  const SizedBox(width: Space.s12),
                  Flexible(child: shown),
                ],
              ),
      );
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Shrinks rather than breaking a long sum.
        PosterText(
          '${_iOwe ? l10n.settleYouPaidThem(_first) : l10n.settleTheyPaidYou(_first)} '
          '${_money(total)}',
          style: FincyType.say26,
        ),
        const SizedBox(height: Space.s16),
        for (final p in counted)
          line(_partTitle(l10n, p), _money(p.paise), sum: true),
        line(l10n.settleAfterThis, _after(l10n, _leftAfter(total))),
        InkWell(
          key: const ValueKey('settle-when'),
          onTap: () async {
            final picked = await showFincyDatePicker(
              context,
              today: today,
              initial: _date,
              marked: payment == null
                  ? null
                  : istDay(payment.payment!.occurredAt),
              markedLabel: l10n.splitDatePaidMark,
            );
            if (picked != null && mounted) {
              setState(() {
                _day = picked;
                _sentDay = null;
              });
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: line(l10n.settleWhen, splitDateText(l10n, _date, today)),
          ),
        ),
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
        if (_leftOut(_Over.trim))
          Text(l10n.settleOutside(_money(_outside)), style: _small),
      ],
    );
    return (
      body,
      [
        Text(
          l10n.settleRecordsOnly,
          textAlign: TextAlign.center,
          style: _small,
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('settle-record'),
          label: l10n.settleRecord(_money(total)),
          onPressed: _busy
              ? null
              : () => _record(total, paid: _iOwe, parts: counted),
        ),
      ],
    );
  }
}
