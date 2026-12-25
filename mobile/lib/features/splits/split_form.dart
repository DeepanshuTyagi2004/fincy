import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show LedgerEntry, Paise;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/api/api_exception.dart';
import '../../app/auth/entitlement.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_calculator.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/section_header.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/states.dart';
import '../../app/format.dart';
import '../../app/user_name.dart';
import '../profile/profile_providers.dart';
import '../transaction/swipe_to_split.dart' show splitArgsFor;
import '../../app/theme/pigments.dart';
import 'add_person_sheet.dart';
import 'invite_to_fincy_sheet.dart';
import 'pending_people.dart';
import 'split_date_row.dart';
import 'split_gate.dart';
import 'split_form_popup.dart';
import 'split_how.dart';
import 'split_note_row.dart';
import 'split_payment_step.dart';
import 'split_detail_sheet.dart' show shareSplit;
import 'split_photos_row.dart';
import 'split_receipt.dart';
import 'split_math.dart';
import 'split_plan.dart';
import 'split_request.dart';
import 'split_save.dart';
import 'split_snapshot.dart';
import 'split_steps.dart';
import 'split_usage.dart';
import 'split_who_step.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// What the new-split screen starts with: a payment to split, or a group.
class SplitNewArgs {
  const SplitNewArgs({
    this.paise,
    this.note,
    this.groupId,
    this.txnId,
    this.payee,
    this.sourceLine,
    this.occurredOn,
    this.personId,
  });

  final int? paise;
  final String? note;
  final String? groupId;

  /// Picked from the start, when the split starts from their page. A group
  /// brings all its members, so it counts only without one.
  final String? personId;

  /// The day the money was spent: the payment's IST day when the split starts
  /// from a payment, else null for today (IST).
  final DateTime? occurredOn;

  /// The payment being split, when the split starts from a Just paid card.
  final int? txnId;

  /// Popup header: who the payment went to, and the payment's meta line
  /// (the one the Today card shows).
  final String? payee;
  final String? sourceLine;
}

class _Who {
  const _Who(this.id, this.name, this.hue, {this.pending = false});

  final String id;
  final String name;
  final String? hue;
  final bool pending;
}

/// How a [SplitForm] ended.
enum SplitResult { saved, cancelled }

/// What stands before a new split's form (spec B): asking the server, the 10
/// second wait, the daily limit, or nothing.
enum _Gate { asking, wait, limit, open }

/// Where a [SplitForm] is shown. A page pushes the countdown and the limit as
/// screens; a popup (the payment alert) and a sheet (the in-app drawer) are
/// one compact sheet and show them inside themselves.
enum SplitFormHost { page, popup, sheet }

/// The body of the split screen: amount, who shares it, who paid and how it
/// is divided (equally, by amounts, percentages, shares or adjustments). The
/// page keeps its amount and note fields; the popup is a [FincyBottomSheet]
/// with the payment in its header. Fincy users go to `POST /v1/splits`; a
/// person not on Fincy yet is kept on this device only, never sent to the
/// server. The server answers with the countdown (409) or the block (402);
/// the form follows it and never counts splits itself. Shared by the full
/// screen and the popup a payment alert opens.
class SplitForm extends ConsumerStatefulWidget {
  const SplitForm({
    super.key,
    this.args = const SplitNewArgs(),
    required this.onDone,
    this.host = SplitFormHost.page,
    this.onOpenApp,
    this.editing,
    this.onSaved,
    this.onViewSplit,
  });

  final SplitNewArgs args;

  /// A saved split to change: the form starts from it and saves with an edit
  /// (no countdown, no new split used).
  final Expense? editing;

  /// Called once, when the split is saved (or cancelled in the popup).
  final void Function(SplitResult result) onDone;
  final SplitFormHost host;

  /// Called as the receipt shows, before [onDone]: the sheet can be swiped
  /// away from there.
  final VoidCallback? onSaved;

  /// The receipt's "View split": leaves and opens the saved split.
  final ValueChanged<String>? onViewSplit;

  /// Popup and sheet: opens the app at a route, for the paywall.
  final ValueChanged<String>? onOpenApp;

  @override
  ConsumerState<SplitForm> createState() => _SplitFormState();
}

class _SplitFormState extends ConsumerState<SplitForm> {
  late final int? _startPaise = widget.editing?.paise ?? widget.args.paise;
  late final TextEditingController _amount = TextEditingController(
    text: _startPaise == null ? '' : paiseToField(_startPaise),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.editing != null
        ? widget.editing!.note ?? ''
        : widget.args.note ?? '',
  );
  late final _picked = <String>[
    if (widget.args.groupId == null) ?widget.args.personId,
  ];

  /// People of the split being edited that the user took off the form. They
  /// stay off: only a tap on their chip brings them back.
  final _removed = <String>{};

  /// Fincy people picked or connected while the form is open: shown at once,
  /// before the people list is read again.
  final _added = <String, _Who>{};
  late String? _groupId = widget.editing?.groupId ?? widget.args.groupId;
  SplitPlan _plan = const SplitPlan();

  /// The How step's number pad is open: Back closes it before anything else.
  bool _padOpen = false;

  /// Popup only: where the form tells the popup what Back does.
  PopupBack? _popupBack;

  /// The day the money was spent (IST calendar day).
  late DateTime _day =
      widget.editing?.occurredOn ??
      widget.args.occurredOn ??
      istDay(ref.read(nowProvider));

  /// An edit starts from the saved split once the user's id is known.
  bool _seeded = false;

  /// An edit of a group split has taken off the members who are not on it.
  bool _groupSeeded = false;
  bool _busy = false;
  String? _error;

  /// Set with the needsJoin block: who to offer the invite message for.
  PendingMember? _needsJoin;
  bool _notConnected = false;

  /// Sent with every try of this form: a retry never saves a second split. An
  /// earlier form's takes its place when this is the same split, unanswered.
  String _clientId = const Uuid().v4();

  /// The photos on the split: an edit starts from the ones it has. The row
  /// keeps the list; Save waits for its uploads.
  late final _photos = SplitPhotosController([...?widget.editing?.fileIds])
    ..addListener(() {
      if (mounted) setState(() => _error = null);
    });

  /// The in-app drawer opened with no payment to split (not from a payment,
  /// not an edit, no amount): it starts with the Payment step (#186). The
  /// payment alert's popup always has its payment.
  late final bool _needsPayment =
      widget.host == SplitFormHost.sheet &&
      widget.editing == null &&
      widget.args.txnId == null &&
      widget.args.paise == null;

  /// The steps this drawer has, in order.
  late final List<SplitStep> _steps = [
    if (_needsPayment) SplitStep.payment,
    SplitStep.who,
    SplitStep.how,
    SplitStep.details,
  ];

  /// The payment being split: what the form started with, or what the Payment
  /// step chose (its amount, payee, day and the payment it links to).
  late SplitNewArgs _payment = widget.args;

  /// Payment step: the amount is typed by hand, not picked from a payment.
  bool _manual = false;

  /// Popup only: the amount is a field (the payment's amount is the default).
  /// The Payment step takes the amount first, so there it is not a field.
  late bool _editAmount = _startPaise == null && !_needsPayment;

  /// The pencil was just tapped, so the field shows with its pad open.
  bool _pencilTapped = false;

  void _changeAmount() {
    setState(() => _editAmount = _pencilTapped = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _pencilTapped = false);
  }

  /// Popup and sheet: the step showing. An edit opens on Details.
  late SplitStep _step = widget.editing != null
      ? SplitStep.details
      : _steps.first;

  /// The group detail last handed to the saved copy.
  GroupDetail? _remembered;

  /// Asked once, before the form of a new split. An edit never asks.
  late _Gate _gate = widget.editing == null ? _Gate.asking : _Gate.open;
  int? _splitsToday;

  /// The split just saved, shown as its receipt (not in the popup, and not
  /// for an edit).
  ({Expense expense, String me, Map<String, String> names, String? group})?
  _receipt;

  /// The ticket of a wait sat through before the form: sent with the save, so
  /// the user never waits twice for one split.
  String? _ticket;

  /// Popup only: the countdown is running inside the form (it completes with
  /// the ticket, or null when the user gives up) ...
  Completer<String?>? _wait;

  /// ... or the free splits are used up.
  bool _limited = false;

  /// Popup and sheet: one compact sheet, not a page.
  bool get _compact => widget.host != SplitFormHost.page;

  @override
  void initState() {
    super.initState();
    // Premium never waits, so there is nothing to ask.
    if (ref.read(entitlementProvider).premium) _gate = _Gate.open;
    if (_gate == _Gate.asking) unawaited(_askAllowance());
  }

  /// The server alone decides; with no answer (offline, slow, an older
  /// server) the form opens and saving enforces the rules as before.
  Future<void> _askAllowance() async {
    var answer = const SplitAllowance(SplitGateStep.open);
    try {
      answer = await ref
          .read(splitsRepositoryProvider)
          .allowance()
          .timeout(SplitsTokens.allowanceWait);
    } on Object {
      // Open, see above.
    }
    if (!mounted) return;
    setState(() {
      _splitsToday = answer.splitsToday;
      _gate = switch (answer.step) {
        SplitGateStep.open => _Gate.open,
        SplitGateStep.wait => _Gate.wait,
        SplitGateStep.limit => _Gate.limit,
      };
    });
  }

  /// The wait or the limit in place of the form; null when the form shows.
  Widget? _gateView(AppLocalizations l10n) {
    // Premium never waits: bought from here, the form opens.
    ref.listen(entitlementProvider.select((e) => e.premium), (_, premium) {
      if (premium && _gate != _Gate.open) setState(() => _gate = _Gate.open);
    });
    final premium = _compact
        ? widget.onOpenApp == null
              ? null
              : () => widget.onOpenApp!(Routes.paywall)
        : () {
            context.push(Routes.paywall);
          };
    return switch (_gate) {
      _Gate.open => null,
      _Gate.asking => const Wrap(
        spacing: Space.s8,
        runSpacing: Space.s8,
        children: [
          SplitFacePlaceholder(),
          SplitFacePlaceholder(),
          SplitFacePlaceholder(),
        ],
      ),
      _Gate.wait => SplitWaitView(
        splitsToday: _splitsToday,
        onPremium: premium,
        continueLabel: _needsPayment
            ? l10n.splitsWaitChoose
            : l10n.splitsWaitContinue,
        thenLabel: _needsPayment
            ? l10n.splitsWaitThenPick
            : l10n.splitsWaitThenForm,
        onResult: (ticket) {
          // Closing the wait closes the split.
          if (ticket == null) return widget.onDone(SplitResult.cancelled);
          setState(() {
            _ticket = ticket;
            _gate = _Gate.open;
          });
        },
      ),
      _Gate.limit => SplitLimitView(
        onPremium: premium,
        onNotNow: () => widget.onDone(SplitResult.cancelled),
      ),
    };
  }

  /// Starts the form from the split being edited: who paid and what each owes
  /// as exact amounts, the people outside a group as picked.
  void _seedFromEditing(String me) {
    final e = widget.editing!;
    String key(String userId) => userId == me ? 'me' : userId;
    _picked
      ..clear()
      ..addAll({
        for (final id in [e.payerUserId, for (final s in e.shares) s.userId])
          if (id != me) id,
      });
    final inputs = {for (final s in e.shares) key(s.userId): s.paise};
    _plan = SplitPlan(
      type: SplitType.exact,
      payerId: key(e.payerUserId),
      inputs: inputs,
      // Every saved amount stays put until handed back.
      typed: inputs.keys.toSet(),
      among: {'me', key(e.payerUserId), ...inputs.keys},
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _popupBack = PopupBack.maybeOf(context);
  }

  @override
  void dispose() {
    _popupBack?.step = null;
    for (final c in [_amount, _note]) {
      c.dispose();
    }
    _photos.dispose();
    super.dispose();
  }

  int? get _total => parsePaise(_amount.text);

  /// More than the server takes: said at once, and nothing goes on or out.
  bool get _tooLarge => (_total ?? 0) > maxSplitPaise;

  /// Less than a split can be: said at once, and nothing goes on or out. An older split's own amount
  /// may stay as it is.
  bool get _tooSmall {
    final total = _total;
    return total != null &&
        total < minSplitPaise &&
        total != widget.editing?.paise;
  }

  bool get _badAmount => _tooLarge || _tooSmall;

  String? get _myName {
    final name = ref.watch(userNameProvider);
    return name.isEmpty ? null : name;
  }

  /// The payer and the share holders of the split being edited, besides the
  /// user. They stay on the form until the user removes them: an edit never
  /// drops or replaces anyone the user did not change.
  Set<String> _editIds(String? me) => {
    for (final id in [
      ?widget.editing?.payerUserId,
      for (final s in widget.editing?.shares ?? const <Share>[]) s.userId,
    ])
      if (id != me) id,
  };

  /// The people sharing the bill besides the user, in display order.
  List<_Who> _participants(
    Map<String, _Who> directory,
    List<Member>? groupMembers,
    String? me,
    PendingState state,
  ) {
    final people = _chosen(directory, groupMembers, me, state);
    return [
      ...people,
      for (final id in _editIds(me))
        if (!_removed.contains(id) && !people.any((p) => p.id == id))
          directory[id]!,
    ];
  }

  /// A group's split is its current members (less those taken off); without
  /// a group it is the people picked. Never a mix (#186).
  List<_Who> _chosen(
    Map<String, _Who> directory,
    List<Member>? groupMembers,
    String? me,
    PendingState state,
  ) => _groupId != null
      ? [
          for (final m in groupMembers ?? const <Member>[])
            if (m.userId != me && !_removed.contains(m.userId))
              _Who(m.userId, m.name, m.orbHue),
        ]
      : [
          for (final id in _picked)
            if (directory[id] != null) directory[id]!,
        ];

  List<String> _ids(List<_Who> people) => ['me', for (final p in people) p.id];

  /// The plan without anyone who left the split: their inputs and ticks go,
  /// the type stays. A payer who left becomes you again.
  SplitPlan _pruned(List<String> ids) {
    final keep = ids.toSet();
    final plan = _plan;
    if (keep.containsAll(plan.out) &&
        keep.containsAll(plan.inputs.keys) &&
        keep.containsAll(plan.typed) &&
        keep.containsAll(plan.among ?? const {}) &&
        keep.contains(plan.payerId)) {
      return plan;
    }
    return plan.copyWith(
      payerId: keep.contains(plan.payerId) ? plan.payerId : 'me',
      out: {...plan.out}..retainAll(keep),
      inputs: {
        for (final e in plan.inputs.entries)
          if (keep.contains(e.key)) e.key: e.value,
      },
      typed: plan.typed.intersection(keep),
      among: plan.among?.intersection(keep),
    );
  }

  SplitCalc? _calc(List<_Who> people) {
    final total = _total;
    return total == null ? null : _compute(total, _ids(people), _plan);
  }

  /// The shares, with small ones allowed only where a saved split already has
  /// them: its note or photos can still be changed.
  SplitCalc _compute(int total, List<String> ids, SplitPlan plan) {
    final calc = computeSplit(total: total, ids: ids, plan: plan);
    final saved = widget.editing;
    if (!calc.tooSmall || saved == null) return calc;
    final small = computeSplit(
      total: total,
      ids: ids,
      plan: plan,
      allowSmall: true,
    );
    final me = ref.read(meIdProvider).value;
    String server(String id) => id == 'me' ? me ?? id : id;
    final now = {
      for (final (i, share) in small.shares!.indexed)
        if (share > 0) server(ids[i]): share,
    };
    final before = {
      for (final s in saved.shares)
        if (s.paise > 0) s.userId: s.paise,
    };
    return server(plan.payerId) == saved.payerUserId && mapEquals(now, before)
        ? small
        : calc;
  }

  /// Puts [id] in or out of the split. In a group the members are in unless
  /// taken off ([_removed]); without a group people are in once picked.
  void _toggle(String id, {required bool selected}) {
    setState(() {
      _error = null;
      if (selected) {
        _picked.remove(id);
        _removed.add(id);
      } else {
        // In a group a member only comes back; no one is picked beside it.
        if (_groupId == null) _picked.add(id);
        _removed.remove(id);
      }
    });
  }

  /// A group brings its own members, all in, and clears any individuals; no
  /// group leaves everyone to pick one by one (#186).
  void _pickGroup(String? id) {
    setState(() {
      _error = null;
      _needsJoin = null;
      _groupId = id;
      _removed.clear();
      _picked.clear();
    });
  }

  /// Payment step: the payment tapped fills the amount, note, day and link.
  void _pickPayment(LedgerEntry entry) {
    final args = splitArgsFor(context, entry);
    setState(() {
      _error = null;
      _payment = args;
      _amount.text = paiseToField(args.paise!);
      _note.text = args.note ?? '';
      _day = args.occurredOn!;
      _step = SplitStep.who;
    });
  }

  /// Payment step: switches between the list and typing an amount. Either
  /// way the payment chosen so far is dropped, so nothing stale stays linked.
  void _setManual(bool manual) {
    setState(() {
      _error = null;
      _manual = manual;
      _payment = SplitNewArgs(groupId: widget.args.groupId);
      _day = istDay(ref.read(nowProvider));
      _amount.clear();
      _note.clear();
    });
  }

  /// Payment step, by hand: the amount is in, on to Who.
  void _paymentNext() {
    if (_total == null) {
      return setState(
        () => _error = AppLocalizations.of(context).splitsNeedAmount,
      );
    }
    if (_tooSmall) return;
    setState(() {
      _error = null;
      _step = SplitStep.who;
    });
  }

  /// Moves to [step]; the header only offers Who and the earlier steps until
  /// a person is picked. How needs the amount.
  void _goStep(SplitStep step) {
    final l10n = AppLocalizations.of(context);
    if (step == SplitStep.how && _total == null) {
      return setState(() => _error = l10n.splitsNeedAmount);
    }
    if (step == SplitStep.how && _badAmount) return;
    setState(() {
      _error = null;
      _step = step;
      _padOpen = false;
    });
  }

  /// System Back in the drawer: one step back, as the header's arrow does.
  /// False leaves it to the route: a sheet over the drawer, the number pad, a
  /// save in flight, or the first step. Not a PopScope, which would also block
  /// a tap outside and a swipe down.
  Future<bool> _backStep(VoidCallback? back) async {
    if (back == null || _padOpen || !ModalRoute.of(context)!.isCurrent) {
      return false;
    }
    back();
    return true;
  }

  /// Opens the add-people sheet. A person already on Fincy is picked at once;
  /// an invite sent (in a group) or a person not on Fincy needs nothing more
  /// here: the latter is blocked at save until they join (needsJoin).
  /// The phone's contact list, over the add-person sheet: backing out of the
  /// list leaves the sheet, where a number can be typed.
  Future<void> _addPerson() async {
    final picked = await showAddPersonSheet(
      context,
      groupId: _groupId,
      start: AddPersonStart.contacts,
    );
    if (!mounted || picked == null) return;
    _onPicked(picked);
  }

  void _onPicked(PickedPerson picked) {
    switch (picked) {
      case LocalPerson(:final member):
        setState(() {
          _error = null;
          _needsJoin = null;
          _picked.add(member.id);
        });
      case FincyPerson(:final member, invited: false):
        refreshSplits(ref);
        setState(() {
          _error = null;
          _added[member.userId] = _Who(
            member.userId,
            member.name,
            member.orbHue,
          );
          _removed.remove(member.userId);
          if (!_picked.contains(member.userId)) _picked.add(member.userId);
        });
      case FincyPerson():
        break;
    }
  }

  void _inviteNeedsJoin(PendingMember? who) {
    if (who != null) {
      showInviteToFincy(context, name: who.name, phone: who.phone, id: who.id);
    }
  }

  /// Null for notAddingUp: the mismatch already shows as the red line, so it
  /// is not said twice.
  String? _blockMessage(AppLocalizations l10n, SplitBlock block) =>
      switch (block) {
        SplitBlock.nobody => l10n.splitsNeedPeople,
        SplitBlock.noOtherShare => l10n.splitsNeedOtherShare,
        SplitBlock.notAddingUp => null,
        SplitBlock.needsAccount => l10n.splitsDeviceOnlyPeople,
        SplitBlock.needsJoin => null,
        SplitBlock.zeroShareNeedsGroup => l10n.splitPickGroupToSkipYou,
      };

  /// [me] is null when the server's part could not be loaded: nothing can be
  /// saved then (needsAccount).
  Future<void> _save(List<_Who> people, String? me) async {
    final l10n = AppLocalizations.of(context);
    final total = _total;
    if (total == null) return setState(() => _error = l10n.splitsNeedAmount);
    if (_badAmount) return;
    if (_photos.uploading) {
      setState(() {
        _busy = true;
        _error = null;
      });
      await _photos.settle();
      if (!mounted) return;
      setState(() => _busy = false);
    }
    if (_photos.failed) {
      return setState(() => _error = l10n.splitsPhotoFailed);
    }
    final ids = _ids(people);
    final note = _note.text.trim();
    final shares = _compute(total, ids, _plan).shares;
    final draft = buildSplitDraft(
      total: total,
      ids: ids,
      shares: shares,
      payerId: _plan.payerId,
      meUserId: me,
      groupId: _groupId,
      note: note,
      occurredOn: _day,
      // The photos left on the form: an edit sends the full set, since
      // leaving one out removes it.
      fileIds: _photos.ids,
    );
    final block = draft.block;
    if (block == SplitBlock.needsJoin) {
      // The draft is blocked only by a pending person on the form.
      final who = people.firstWhere((p) => p.pending);
      final pendingPerson = ref
          .read(pendingPeopleProvider)
          .value
          ?.member(who.id);
      return setState(() {
        _needsJoin = pendingPerson;
        _error = l10n.splitNeedsJoin(who.name);
      });
    }
    if (block != null) {
      return setState(() {
        _needsJoin = null;
        _error = _blockMessage(l10n, block);
      });
    }
    final request = draft.server!;
    final editing = widget.editing;

    // Someone added after the amounts were chosen has none: say so.
    final among = _plan.among;
    final left = [
      if (_plan.type != SplitType.equal && among != null && shares != null)
        for (final (i, p) in people.indexed)
          if (!among.contains(p.id) && shares[i + 1] == 0) p.name,
    ];
    if (left.isNotEmpty) {
      final go = await showFincyDialog<bool>(
        context,
        builder: (dialog) => SilkDialog(
          title: l10n.splitNoShareTitle,
          message: l10n.splitNoShareMessage(left.join(', '), left.length),
          confirmLabel: l10n.splitNoShareSave,
          onConfirm: () => Navigator.of(dialog).pop(true),
          secondaryLabel: l10n.splitNoShareChange,
          onSecondary: () => Navigator.of(dialog).pop(false),
        ),
      );
      if (!mounted || go == null) return;
      if (!go) {
        final hue = ref.read(profileProvider).value?.orbHue.name;
        return _openHow(_howPeople(l10n, people, hue));
      }
    }

    setState(() {
      _busy = true;
      _error = null;
      _needsJoin = null;
      _notConnected = false;
    });
    try {
      final saver = ref.read(splitSaverProvider);
      Future<SplitOutcome> send(SplitRequest request) => saver.split(
        request,
        editing: editing,
        clientId: _clientId,
        onClientId: (id) => _clientId = id,
        txnId: _payment.txnId,
        meId: me,
        used: [
          ?_groupId,
          for (final p in people)
            if (!p.pending) p.id,
        ],
      );
      final ticket = _ticket;
      var outcome = await send(
        ticket == null ? request : request.withTicket(ticket),
      );
      if (outcome is SplitNeedsCountdown) {
        if (!mounted) return;
        final ticket = await _waitForTicket();
        if (!mounted) return;
        // Kept: a send that fails must not cost a second wait.
        _ticket = ticket;
        if (ticket == null) {
          setState(() => _busy = false);
          // The popup has nothing behind the wait to go back to.
          if (_compact) widget.onDone(SplitResult.cancelled);
          return;
        }
        outcome = await send(request.withTicket(ticket));
      }
      switch (outcome) {
        case SplitSaved(:final expense):
          if (!mounted) return;
          if (editing != null ||
              me == null ||
              widget.host == SplitFormHost.popup) {
            return widget.onDone(SplitResult.saved);
          }
          widget.onSaved?.call();
          setState(() {
            _busy = false;
            _receipt = (
              expense: expense,
              me: me,
              names: {for (final p in people) p.id: p.name},
              group: ref
                  .read(groupsProvider)
                  .value
                  ?.where((g) => g.id == expense.groupId)
                  .firstOrNull
                  ?.name,
            );
          });
        case SplitLimitReached():
          if (!mounted) return;
          setState(() => _busy = false);
          if (_compact) {
            setState(() => _limited = true);
          } else {
            await context.push<void>(Routes.splitLimit);
          }
        case SplitNeedsCountdown():
          // The ticket was refused: the server wants another wait.
          _ticket = null;
          if (mounted) {
            setState(() {
              _busy = false;
              _error = l10n.splitsSaveFailed;
            });
          }
      }
    } on Object catch (e) {
      if (!mounted) return;
      final notConnected = isNotConnected(e);
      // The saved people may be out of date: read them again, save nothing.
      final stale =
          notConnected ||
          (e is ApiException && e.status == 400 && e.code == 'invalid_members');
      // An earlier try got through: show it.
      final sent = isAlreadySaved(e);
      if (stale || sent) refreshSplits(ref);
      setState(() {
        _busy = false;
        _notConnected = notConnected;
        _error =
            outOfGroupMessage(l10n, e) ??
            (sent
                ? l10n.splitsAlreadySaved
                : stale
                ? l10n.splitPeopleChanged
                : l10n.splitsSaveFailed);
      });
    }
  }

  /// Drops picks the fresh people no longer include (never a pending person,
  /// who lives on this device, nor one just added here, nor anyone on the
  /// split being edited).
  void _dropMissing(SplitData data) {
    if (!data.fresh) return;
    final ids = {
      for (final m in data.people) m.userId,
      ..._added.keys,
      ..._editIds(data.meId),
    };
    final before = _picked.length;
    _picked.removeWhere(
      (id) => !id.startsWith(pendingIdPrefix) && !ids.contains(id),
    );
    if (_picked.length != before) setState(() {});
  }

  Widget _receiptView(
    AppLocalizations l10n,
    ({Expense expense, String me, Map<String, String> names, String? group})
    saved,
  ) {
    final me = saved.me;
    String nameOf(String id) =>
        id == me ? l10n.splitsYou : saved.names[id] ?? l10n.splitsSomeone;
    String inline(String id) => id == me ? l10n.splitPayerYou : nameOf(id);
    final view = widget.onViewSplit;
    final slip = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SplitReceipt(
          expense: saved.expense,
          group: saved.group,
          me: me,
          nameOf: nameOf,
          inline: inline,
        ),
        if (view != null) ...[
          const SizedBox(height: Space.s8),
          FincyButton(
            key: const ValueKey('saved-view'),
            kind: FincyButtonKind.text,
            label: l10n.splitsViewSplit,
            onPressed: () => view(saved.expense.id),
          ),
        ],
      ],
    );
    final actions = ButtonPair(
      secondary: FincyButton(
        key: const ValueKey('saved-done'),
        kind: FincyButtonKind.outline,
        label: l10n.splitDone,
        onPressed: () => widget.onDone(SplitResult.saved),
      ),
      primary: FincyButton(
        key: const ValueKey('saved-share'),
        icon: Icons.ios_share,
        label: l10n.splitsDetailShare,
        onPressed: () =>
            shareSplit(context, ref, saved.expense, me: me, nameOf: nameOf),
      ),
    );
    if (widget.host == SplitFormHost.sheet) {
      return FincyBottomSheet(
        title: l10n.splitsSavedTitle,
        pinned: actions,
        child: slip,
      );
    }
    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.splitsSavedTitle),
          slip,
        ],
      ),
      actions: actions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Set again below when a step has one before it.
    _popupBack?.step = null;
    if (_receipt case final saved?) return _receiptView(l10n, saved);
    ref.listen(splitDataProvider, (_, next) {
      if (next.value case final data?) _dropMissing(data);
    });
    final data = ref.watch(splitDataProvider);
    final pending = ref.watch(pendingPeopleProvider);
    final group = _groupId == null
        ? null
        : ref.watch(groupDetailProvider(_groupId!));
    final detail = group?.value;
    if (detail != null && !identical(detail, _remembered)) {
      // A group's members are kept for the next popup once they are known.
      _remembered = detail;
      unawaited(
        ref
            .read(splitSnapshotProvider.notifier)
            .rememberGroup(detail.id, detail.members),
      );
    }

    // The popup is one sheet; the page has its own scaffold around the form.
    Widget framed(Widget child) =>
        _compact ? FincyBottomSheet(child: child) : child;

    // The saved copy may have no `me`: then only the device's people.
    final loaded = data.value;
    final serverError = loaded?.meId == null ? loaded?.error : null;
    final groupError = group?.error;
    final members = group?.value?.members ?? loaded?.groupMembers[_groupId];
    final gate = _gateView(l10n);
    if (gate != null) {
      return framed(
        _compact
            ? gate
            : SingleChildScrollView(
                padding: const EdgeInsets.all(Space.screen),
                child: gate,
              ),
      );
    }
    final openApp = widget.onOpenApp;
    final popupPremium = openApp == null ? null : () => openApp(Routes.paywall);
    if (_wait case final wait?) {
      return framed(
        SplitWaitView(
          continueLabel: l10n.splitsSave,
          thenLabel: l10n.splitsWaitThenSave,
          onPremium: popupPremium,
          onResult: wait.complete,
        ),
      );
    }
    if (_limited) {
      return framed(
        SplitLimitView(
          onPremium: popupPremium,
          onNotNow: () => setState(() => _limited = false),
        ),
      );
    }
    if (!pending.hasValue) {
      if (pending.hasError) {
        return framed(
          ErrorState(
            title: l10n.splitsErrorTitle,
            message: l10n.splitsErrorMessage,
            actionLabel: l10n.splitsErrorRetry,
            onAction: () => ref.invalidate(pendingPeopleProvider),
          ),
        );
      }
      // The popup shows its shape at once, never a loader with text.
      return _compact
          ? framed(
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  for (var i = 0; i < 3; i++) const SplitFacePlaceholder(),
                ],
              ),
            )
          : LoadingState(message: l10n.splitsLoading);
    }
    if (_groupId != null &&
        members == null &&
        (serverError ?? groupError) != null) {
      // A group's split needs the group: no device-only form for it.
      return framed(
        networkErrorStateFor(
          (serverError ?? groupError)!,
          onRetry: _retry,
          fallbackTitle: l10n.splitsErrorTitle,
          fallbackMessage: l10n.splitsErrorMessage,
        ),
      );
    }
    final state = pending.requireValue;
    final me = loaded?.meId;
    final directory = <String, _Who>{
      for (final m in loaded?.people ?? const <Member>[])
        m.userId: _Who(m.userId, m.name, m.orbHue),
      ..._added,
      for (final m in state.members)
        m.id: _Who(m.id, m.name, null, pending: true),
    };
    // The people on a split being edited are known by the split itself, so a
    // payer with no open balance still has a place; the name comes from the
    // people list, the group, or is "Someone".
    final names = {
      for (final m in [...?group?.value?.formerMembers, ...?members])
        m.userId: m,
    };
    for (final id in _editIds(me)) {
      final known = names[id];
      directory.putIfAbsent(
        id,
        () => _Who(id, known?.name ?? l10n.splitsSomeone, known?.orbHue),
      );
    }
    if (!_seeded && me != null && widget.editing != null) {
      _seeded = true;
      _seedFromEditing(me);
    }
    if (!_groupSeeded &&
        me != null &&
        widget.editing != null &&
        _groupId != null &&
        members != null) {
      // Only the people on the split show as in: the other members start
      // off and can be added.
      _groupSeeded = true;
      final onSplit = _editIds(me);
      _removed.addAll([
        for (final m in members)
          if (m.userId != me && !onSplit.contains(m.userId)) m.userId,
      ]);
    }
    final people = _participants(directory, members, me, state);
    final ids = _ids(people);
    final total = _total;
    final pruned = _pruned(ids);
    // A quick "owed everything" choice follows the amount as it changes.
    _plan = total == null ? pruned : pruned.rebased(total, ids);
    return _form(
      context,
      me: me,
      serverError: serverError,
      // A saved split keeps its group: the group cannot be changed.
      groups: widget.editing != null
          ? const []
          : orderByUsage(
              loaded?.groups ?? const <Group>[],
              (g) => g.id,
              (g) => g.name,
              loaded?.usage ?? const SplitUsage(),
            ),
      usage: loaded?.usage ?? const SplitUsage(),
      directory: directory,
      state: state,
      people: people,
      groupMembers: members,
      // Nothing to draw the server's people from yet.
      waiting: _groupId == null ? loaded == null : members == null,
    );
  }

  /// The 409 wait: a screen in the page, inside the form in the popup.
  Future<String?> _waitForTicket() {
    if (!_compact) return context.push<String>(Routes.splitWait);
    final wait = Completer<String?>();
    setState(() => _wait = wait);
    return wait.future.whenComplete(() {
      if (mounted) setState(() => _wait = null);
    });
  }

  void _retry() {
    ref.invalidate(meIdProvider);
    refreshSplits(ref);
  }

  List<SplitHowPerson> _howPeople(
    AppLocalizations l10n,
    List<_Who> people,
    String? meHue,
  ) => [
    SplitHowPerson(id: 'me', name: l10n.splitsYou, hue: meHue, onFincy: true),
    for (final p in people)
      SplitHowPerson(id: p.id, name: p.name, hue: p.hue, onFincy: !p.pending),
  ];

  /// The page opens the How to split step as a sheet over itself; the popup
  /// swaps its own content ([_how]).
  Future<void> _openHow(List<SplitHowPerson> people) async {
    final total = _total;
    if (total == null) {
      return setState(
        () => _error = AppLocalizations.of(context).splitsNeedAmount,
      );
    }
    if (_badAmount) return;
    if (_compact) return setState(() => _step = SplitStep.how);
    final plan = await showFincyBottomSheet<SplitPlan>(
      context,
      builder: (sheet) => SplitHow(
        total: total,
        people: people,
        plan: _plan,
        compute: (plan) =>
            _compute(total, [for (final p in people) p.id], plan),
        onDone: (plan) => Navigator.of(sheet).pop(plan),
        onBack: () => Navigator.of(sheet).pop(),
      ),
    );
    if (plan != null && mounted) {
      setState(() {
        _error = null;
        _plan = plan;
      });
    }
  }

  /// The pinned line (popup) and the footer (page): what the split comes to
  /// for the user, or the reason it cannot be saved yet. Null when there is
  /// nothing to say.
  (String?, bool) _line(
    AppLocalizations l10n,
    SplitCalc? calc,
    List<_Who> people,
  ) {
    final total = _total;
    if (total == null || people.isEmpty || calc == null || _tooSmall) {
      return (null, false);
    }
    final shares = calc.shares;
    if (shares == null) {
      return (splitStatusText(l10n, calc, _plan.type), true);
    }
    return (
      splitSummaryLine(l10n, total: total, shares: shares, plan: _plan),
      false,
    );
  }

  /// What a row says about a person: who paid, who owes whom.
  String _rowNote(AppLocalizations l10n, _Who who, List<_Who> everyone) {
    if (who.id == _plan.payerId) return l10n.splitsPaidTheBill;
    if (who.pending) return l10n.splitsNotOnFincy;
    if (_plan.payerId == 'me') return l10n.splitsWillOweYou;
    final payer = everyone.firstWhere((p) => p.id == _plan.payerId);
    return l10n.splitsOwesPerson(payer.name);
  }

  Widget _form(
    BuildContext context, {
    required String? me,
    required Object? serverError,
    required List<Group> groups,
    required SplitUsage usage,
    required Map<String, _Who> directory,
    required PendingState state,
    required List<_Who> people,
    required List<Member>? groupMembers,
    required bool waiting,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final total = _total;
    final calc = _calc(people);
    final shares = calc?.shares;
    final meHue = ref.watch(profileProvider).value?.orbHue.name;
    final everyone = <_Who>[_Who('me', l10n.splitsYou, meHue), ...people];
    final howPeople = _howPeople(l10n, people, meHue);

    final amountField = AmountField(
      key: const ValueKey('split-amount'),
      controller: _amount,
      label: l10n.splitsAmountLabel,
      autofocus: _pencilTapped,
      maxPaise: maxSplitPaise,
      onChanged: (_) => setState(() => _error = null),
    );

    final noteField = TextField(
      controller: _note,
      maxLength: splitNoteMaxLength,
      decoration: InputDecoration(labelText: l10n.splitsNoteLabel),
    );
    final ledger = _needsPayment ? ref.watch(ledgerProvider) : null;

    final selectedIds = {for (final p in people) p.id};
    // On the split being edited but no longer in its group.
    final leftIds = _groupId == null || groupMembers == null
        ? const <String>{}
        : {
            for (final id in _editIds(me))
              if (!groupMembers.any((m) => m.userId == id)) id,
          };
    SplitWhoPerson choice(_Who w) => SplitWhoPerson(
      id: w.id,
      name: w.name,
      hue: w.hue,
      selected: selectedIds.contains(w.id),
      pending: w.pending,
      leftGroup: leftIds.contains(w.id),
    );
    final whoPeople = <_Who>[
      // Only people on Fincy are offered. Someone else shows once picked from
      // the contacts, and never beside a group.
      if (_groupId == null)
        for (final m in state.members)
          if (selectedIds.contains(m.id)) directory[m.id]!,
      if (!waiting)
        if (_groupId == null)
          ...orderByUsage(
            directory.values.where((w) => !w.pending),
            (w) => w.id,
            (w) => w.name,
            usage,
          )
        else
          ...orderByUsage(
            [
              for (final m in groupMembers ?? const <Member>[])
                if (m.userId != me) _Who(m.userId, m.name, m.orbHue),
            ],
            (w) => w.id,
            (w) => w.name,
            usage,
          ),
      // Someone who left the group stays while they are on the split.
      for (final id in leftIds) directory[id]!,
    ];
    final whoStep = SplitWhoStep(
      groups: groups,
      groupId: _groupId,
      onGroup: _pickGroup,
      people: [for (final w in whoPeople) choice(w)],
      onPerson: (id) => _toggle(id, selected: selectedIds.contains(id)),
      onContacts: _groupId == null ? _addPerson : null,
      waiting: waiting,
      deviceOnly: serverError != null,
      showSearch: _compact,
      tabbed: widget.host == SplitFormHost.popup,
      me: _myName,
      groupMembers: {
        for (final e
            in (ref.watch(splitDataProvider).value?.groupMembers ??
                    const <String, List<Member>>{})
                .entries)
          e.key: [
            for (final m in e.value) m.userId == me ? l10n.splitsYou : m.name,
          ],
      },
    );

    final dateRow = SplitDateRow(
      day: _day,
      today: istDay(ref.read(nowProvider)),
      paymentDay: widget.editing?.occurredOn ?? _payment.occurredOn,
      onChanged: (day) => setState(() => _day = day),
    );
    final howRow = SplitHowRow(
      summary: splitHowSummary(l10n, _plan, howPeople),
      names: [
        if (people.isNotEmpty) ...[
          _myName ?? l10n.splitsYou,
          ...people.map((p) => p.name),
        ],
      ].take(SplitsTokens.maxStack).toList(),
      amount: total == null ? null : formatRupees(Paise(total)),
      onTap: () => _openHow(howPeople),
    );
    // Below the form, so it never pushes the people out of reach.
    final serverNotice = serverError == null
        ? null
        : ServerPartNotice(error: serverError, onRetry: _retry);
    final save = _busy ? null : () => _save(people, me);
    final photosRow = SplitPhotosRow(controller: _photos);

    final (line, lineIsError) = _line(l10n, calc, people);
    // Someone picked who is not on Fincy yet: say so now, not only at Save.
    final joinWho = people.where((p) => p.pending).firstOrNull;
    final joinMember =
        _needsJoin ??
        (joinWho == null
            ? null
            : state.members.where((m) => m.id == joinWho.id).firstOrNull);
    final errorText = _tooLarge
        ? l10n.splitsAmountTooLarge(formatRupees(const Paise(maxSplitPaise)))
        : _tooSmall
        ? l10n.splitsAmountTooSmall(formatRupees(const Paise(minSplitPaise)))
        : _error ??
              (joinWho == null ? null : l10n.splitNeedsJoin(joinWho.name));

    if (_compact) {
      // The How step needs an amount: without one the form stays on Who.
      final step = _step == SplitStep.how && total == null
          ? SplitStep.who
          : _step;
      final stepAt = _steps.indexOf(step);
      final amount = formatRupees(Paise(total ?? 0));
      final payee = _payment.payee;
      final title = widget.editing != null
          ? l10n.splitEditTitle
          : payee != null && payee.isNotEmpty
          ? l10n.splitPopupTitle(amount, payee)
          : total != null && total > 0
          ? l10n.splitAmountTitle(amount)
          : l10n.splitsNewTitle;
      final joinAction = joinMember == null || errorText == null
          ? null
          : l10n.splitNeedsJoinAction;
      // The amount is fixed once How is showing, so its field is out of the
      // header there and shown on Details.
      final header = SplitPopupHeader(
        title: title,
        sourceLine: _payment.sourceLine,
        payee: _payment.payee,
        editing:
            step == SplitStep.details || (_editAmount && step == SplitStep.who),
        canEditAmount: step == SplitStep.who,
        amountField: amountField,
        onEdit: _changeAmount,
        onBack: stepAt > 0 ? () => _goStep(_steps[stepAt - 1]) : null,
        onClose: () => widget.onDone(SplitResult.cancelled),
        cover:
            widget.host == SplitFormHost.popup &&
                step == SplitStep.who &&
                widget.editing == null
            ? Pigments.plain
            : null,
        amount: amount,
        onOpenPayment: switch (_payment.txnId) {
          null => null,
          final id when widget.host == SplitFormHost.popup =>
            widget.onOpenApp == null
                ? null
                : () => widget.onOpenApp!(Routes.txn(id)),
          final id => () => context.push(Routes.txn(id)),
        },
      );
      final stepHeader = SplitStepHeader(
        step: step,
        steps: _steps,
        canGo: (s) =>
            (widget.editing != null ||
                _steps.indexOf(s) < _steps.indexOf(step)) &&
            (s.index <= SplitStep.who.index || people.isNotEmpty),
        onStep: _goStep,
      );
      final notice = Reveal(
        child: serverNotice == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: Space.s16),
                child: serverNotice,
              ),
      );
      final back = stepAt > 0 && !_busy
          ? () => _goStep(_steps[stepAt - 1])
          : null;
      _popupBack?.step = back == null
          ? null
          : () {
              // The open pad closes itself.
              if (!_padOpen) back();
            };
      final sheet = switch (step) {
        SplitStep.payment => FincyBottomSheet(
          page: step,
          pinned: _manual
              ? SplitPinnedBar(
                  line: null,
                  lineIsError: false,
                  error: errorText,
                  label: l10n.splitsNext,
                  onSave: _paymentNext,
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              stepHeader,
              SplitPaymentStep(
                payments: ledger?.value == null
                    ? null
                    : splittablePayments(ledger!.value!),
                selectedTxnId: _payment.txnId,
                onPick: _pickPayment,
                manual: _manual,
                onManual: _setManual,
                amountField: amountField,
                noteField: noteField,
                today: istDay(ref.read(nowProvider)),
              ),
            ],
          ),
        ),
        SplitStep.who => FincyBottomSheet(
          page: step,
          pinned: SplitPinnedBar(
            line: null,
            lineIsError: false,
            error: errorText,
            label: l10n.splitsNext,
            onSave: people.isEmpty ? null : () => _goStep(SplitStep.how),
            errorActionLabel: joinAction,
            onErrorAction: () => _inviteNeedsJoin(joinMember),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              // The popup's first screen is its silk head and the pick; the
              // steps show from How to split on.
              if (widget.host != SplitFormHost.popup) stepHeader,
              Morph(
                child: KeyedSubtree(
                  key: ValueKey(step),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [whoStep, notice],
                  ),
                ),
              ),
            ],
          ),
        ),
        SplitStep.how => FincyBottomSheet(
          page: step,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              stepHeader,
              Morph(
                child: KeyedSubtree(
                  key: ValueKey(step),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s16),
                      SplitHow(
                        total: total!,
                        people: howPeople,
                        plan: _plan,
                        onChanged: (plan, padOpen) {
                          _plan = plan;
                          _padOpen = padOpen;
                        },
                        compute: (plan) => _compute(total, [
                          for (final p in howPeople) p.id,
                        ], plan),
                        onDone: (plan) => setState(() {
                          _error = null;
                          _plan = plan;
                          _padOpen = false;
                          _step = SplitStep.details;
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SplitStep.details => FincyBottomSheet(
          page: step,
          pinned: SplitPinnedBar(
            line: line,
            lineIsError: lineIsError,
            error: errorText,
            label: l10n.splitsSave,
            onSave: save,
            errorActionLabel: joinAction,
            onErrorAction: () => _inviteNeedsJoin(joinMember),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              stepHeader,
              Morph(
                child: KeyedSubtree(
                  key: ValueKey(step),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s16),
                      howRow,
                      const SizedBox(height: Space.s12),
                      dateRow,
                      const SizedBox(height: Space.s12),
                      SplitNoteRow(controller: _note, photos: photosRow),
                      notice,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      };
      if (widget.host == SplitFormHost.popup) return sheet;
      return BackButtonListener(
        onBackButtonPressed: () => _backStep(back),
        child: sheet,
      );
    }

    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FincyCard(
            padding: FincyCard.inset,
            child: Column(
              children: [
                amountField,
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _note,
                  maxLength: splitNoteMaxLength,
                  decoration: InputDecoration(labelText: l10n.splitsNoteLabel),
                ),
                const SizedBox(height: Space.s12),
                Align(alignment: Alignment.centerLeft, child: photosRow),
              ],
            ),
          ),
          whoStep,
          const SizedBox(height: Space.s24),
          howRow,
          const SizedBox(height: Space.s12),
          dateRow,
          const SizedBox(height: Space.s12),
          MorphSize(
            child: FincyCard(
              child: Column(
                children: separated([
                  for (var i = 0; i < everyone.length; i++)
                    OrbRow(
                      leading: PersonOrb(
                        id: i == 0 ? 'me' : everyone[i].id,
                        name: everyone[i].name,
                        hue: everyone[i].hue,
                        size: SplitsTokens.rowOrb,
                      ),
                      title: everyone[i].name,
                      subtitle: _rowNote(l10n, everyone[i], everyone),
                      trailing: shares == null
                          ? null
                          : AmountText(Paise(shares[i])),
                    ),
                ]),
              ),
            ),
          ),
          Reveal(
            child: serverNotice == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s24),
                      serverNotice,
                    ],
                  ),
          ),
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Reveal(
            child: line == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        line,
                        style: text.bodyLarge!.copyWith(
                          color: lineIsError ? colors.error : colors.text2,
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                    ],
                  ),
          ),
          Reveal(
            child: errorText == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: Space.s12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          errorText,
                          style: text.bodyMedium!.copyWith(color: colors.error),
                        ),
                      ),
                      if (joinMember != null)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => _inviteNeedsJoin(joinMember),
                            child: Text(l10n.splitNeedsJoinAction),
                          ),
                        ),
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
                      const SizedBox(height: Space.s12),
                      const NotConnectedNotice(),
                    ],
                  ),
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            kind: FincyButtonKind.outline,
            label: l10n.splitsSave,
            onPressed: save,
          ),
        ],
      ),
    );
  }
}
