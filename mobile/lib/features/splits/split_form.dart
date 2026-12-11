import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show HandledHow, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/api/api_exception.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../app/format.dart';
import '../profile/profile_providers.dart';
import 'pending_people.dart';
import 'split_form_popup.dart';
import 'split_how.dart';
import 'split_math.dart';
import 'split_plan.dart';
import 'split_request.dart';
import 'split_snapshot.dart';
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
  });

  final int? paise;
  final String? note;
  final String? groupId;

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
enum SplitResult { saved, savedLocal, cancelled }

/// Where a [SplitForm] is shown. A page pushes the countdown and the limit as
/// screens; a popup is one compact sheet and shows them inside itself.
enum SplitFormHost { page, popup }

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
  });

  final SplitNewArgs args;

  /// Called once, when the split is saved (or cancelled in the popup).
  final void Function(SplitResult result) onDone;
  final SplitFormHost host;

  /// Popup only: opens the app at a route, for the paywall.
  final ValueChanged<String>? onOpenApp;

  @override
  ConsumerState<SplitForm> createState() => _SplitFormState();
}

class _SplitFormState extends ConsumerState<SplitForm> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.args.paise == null ? '' : paiseToInput(widget.args.paise!),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.args.note ?? '',
  );
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _picked = <String>[];
  late String? _groupId = widget.args.groupId;
  SplitPlan _plan = const SplitPlan();
  bool _adding = false;
  bool _busy = false;
  String? _error;
  bool _notConnected = false;

  /// Popup only: the amount is a field (the payment's amount is the default).
  late bool _editAmount = widget.args.paise == null;

  /// Popup only: the How to split step is showing in the sheet.
  bool _how = false;

  /// The group detail last handed to the saved copy.
  GroupDetail? _remembered;

  /// Popup only: the countdown is running inside the form (it completes with
  /// the ticket, or null when the user gives up) ...
  Completer<String?>? _wait;

  /// ... or the free splits are used up.
  bool _limited = false;

  bool get _popup => widget.host == SplitFormHost.popup;

  @override
  void dispose() {
    for (final c in [_amount, _note, _name, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _total => parsePaise(_amount.text);

  /// The people sharing the bill besides the user, in display order.
  List<_Who> _participants(
    Map<String, _Who> directory,
    List<Member>? groupMembers,
    String? me,
    PendingState state,
  ) => [
    if (_groupId != null && groupMembers != null)
      for (final m in groupMembers)
        if (m.userId != me) _Who(m.userId, m.name, m.orbHue),
    // People not on Fincy that were put in this group stay in its splits.
    if (_groupId != null)
      for (final m in state.inGroup(_groupId!))
        _Who(m.id, m.name, null, pending: true),
    for (final id in _picked)
      if (directory[id] != null &&
          (_groupId == null
              ? true
              : directory[id]!.pending &&
                    !state.inGroup(_groupId!).any((m) => m.id == id)))
        directory[id]!,
  ];

  List<String> _ids(List<_Who> people) => ['me', for (final p in people) p.id];

  /// The plan without anyone who left the split: their inputs and ticks go,
  /// the type stays. A payer who left becomes you again.
  SplitPlan _pruned(List<String> ids) {
    final keep = ids.toSet();
    final plan = _plan;
    if (keep.containsAll(plan.out) &&
        keep.containsAll(plan.inputs.keys) &&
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
    );
  }

  SplitCalc? _calc(List<_Who> people) {
    final total = _total;
    return total == null
        ? null
        : computeSplit(total: total, ids: _ids(people), plan: _plan);
  }

  void _toggle(String id) {
    setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));
  }

  Future<void> _addPerson() async {
    final l10n = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      setState(() => _error = l10n.splitsPersonInvalid);
      return;
    }
    final member = await ref
        .read(pendingPeopleProvider.notifier)
        .add(_name.text, _phone.text);
    _name.clear();
    _phone.clear();
    if (!mounted) return;
    setState(() {
      _error = null;
      _adding = false;
      _picked.add(member.id);
    });
  }

  String _blockMessage(AppLocalizations l10n, SplitBlock block, int total) =>
      switch (block) {
        SplitBlock.nobody => l10n.splitsNeedPeople,
        SplitBlock.notAddingUp => l10n.splitsCustomMismatch(
          formatRupees(Paise(total), paise: true),
        ),
        SplitBlock.needsAccount => l10n.splitsDeviceOnlyPeople,
        SplitBlock.pendingNeedsYouAsPayer => l10n.splitPayerNotOnFincy,
        SplitBlock.zeroShareNeedsGroup => l10n.splitPickGroupToSkipYou,
      };

  /// [me] is null when the server's part could not be loaded: then only people
  /// not on Fincy can be picked and nothing goes to the server.
  Future<void> _save(List<_Who> people, String? me) async {
    final l10n = AppLocalizations.of(context);
    final total = _total;
    if (total == null) return setState(() => _error = l10n.splitsNeedAmount);
    final ids = _ids(people);
    final note = _note.text.trim();
    final draft = buildSplitDraft(
      total: total,
      ids: ids,
      shares: computeSplit(total: total, ids: ids, plan: _plan).shares,
      payerId: _plan.payerId,
      meUserId: me,
      groupId: _groupId,
      note: note,
      at: ref.read(nowProvider),
    );
    final block = draft.block;
    if (block != null) {
      return setState(() => _error = _blockMessage(l10n, block, total));
    }
    final request = draft.server;

    setState(() {
      _busy = true;
      _error = null;
      _notConnected = false;
    });
    try {
      final repo = ref.read(splitsRepositoryProvider);
      // A split with nobody on Fincy besides the user is local only: no
      // server call, so no free daily split is used for it and it works
      // offline. The limit stays on the server for every split that has one.
      var outcome = request == null
          ? const SplitSaved()
          : await repo.createSplit(request);
      if (outcome is SplitNeedsCountdown) {
        if (!mounted) return;
        final ticket = await _waitForTicket();
        if (!mounted) return;
        if (ticket == null) {
          setState(() => _busy = false);
          // The popup has nothing behind the wait to go back to.
          if (_popup) widget.onDone(SplitResult.cancelled);
          return;
        }
        outcome = await repo.createSplit(request!.withTicket(ticket));
      }
      switch (outcome) {
        case SplitSaved():
          // The device-only entries are written only now, after the server
          // took the split: a failed save leaves nothing behind.
          await ref
              .read(pendingPeopleProvider.notifier)
              .addEntries(draft.local);
          refreshSplits(ref);
          final txnId = widget.args.txnId;
          if (txnId != null) {
            // The split is saved: a failure here must not look like one, or
            // the user would save it twice. The card stays and can be sorted.
            try {
              await ref
                  .read(engineProvider)
                  .markHandled(txnId, HandledHow.split);
            } on Object {
              // Swallowed on purpose, see above.
            }
          }
          if (mounted) {
            widget.onDone(
              request == null ? SplitResult.savedLocal : SplitResult.saved,
            );
          }
        case SplitLimitReached():
          if (!mounted) return;
          setState(() => _busy = false);
          if (_popup) {
            setState(() => _limited = true);
          } else {
            await context.push<void>(Routes.splitLimit);
          }
        case SplitNeedsCountdown():
          // The ticket was refused: the server wants another wait.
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
      if (stale) refreshSplits(ref);
      setState(() {
        _busy = false;
        _notConnected = notConnected;
        _error = stale ? l10n.splitPeopleChanged : l10n.splitsSaveFailed;
      });
    }
  }

  /// Drops picks the fresh people no longer include (never a pending person,
  /// who lives on this device).
  void _dropMissing(SplitData data) {
    if (!data.fresh) return;
    final ids = {for (final m in data.people) m.userId};
    final before = _picked.length;
    _picked.removeWhere(
      (id) => !id.startsWith(pendingIdPrefix) && !ids.contains(id),
    );
    if (_picked.length != before) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
        _popup ? FincyBottomSheet(child: child) : child;

    // The saved copy may have no `me`: then only the device's people.
    final loaded = data.value;
    final serverError = loaded?.meId == null ? loaded?.error : null;
    final groupError = group?.error;
    final members = group?.value?.members ?? loaded?.groupMembers[_groupId];
    if (_wait case final wait?) {
      return framed(
        _PopupWait(onResult: wait.complete, onOpenApp: widget.onOpenApp),
      );
    }
    if (_limited) {
      return framed(
        _PopupLimit(
          onOpenApp: widget.onOpenApp,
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
      return _popup
          ? framed(
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  for (var i = 0; i < 3; i++) const _ChipPlaceholder(),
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
    final directory = <String, _Who>{
      for (final m in loaded?.people ?? const <Member>[])
        m.userId: _Who(m.userId, m.name, m.orbHue),
      for (final m in state.members)
        m.id: _Who(m.id, m.name, null, pending: true),
    };
    final me = loaded?.meId;
    final people = _participants(directory, members, me, state);
    _plan = _pruned(_ids(people));
    return _form(
      context,
      me: me,
      serverError: serverError,
      groups: loaded?.groups ?? const [],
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
    if (!_popup) return context.push<String>(Routes.splitWait);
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

  List<SplitHowPerson> _howPeople(AppLocalizations l10n, List<_Who> people) => [
    SplitHowPerson(
      id: 'me',
      name: l10n.splitsYou,
      hue: ref.watch(profileProvider).value?.orbHue.name,
      onFincy: true,
    ),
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
    if (_popup) return setState(() => _how = true);
    final plan = await showFincyBottomSheet<SplitPlan>(
      context,
      builder: (sheet) => SplitHow(
        total: total,
        people: people,
        plan: _plan,
        onDone: (plan) => Navigator.of(sheet).pop(plan),
        onBack: () => Navigator.of(sheet).pop(),
      ),
    );
    if (plan != null && mounted) setState(() => _plan = plan);
  }

  /// The popup's pinned line: what the split comes to for the user, or the
  /// reason it cannot be saved yet. Null when there is nothing to say.
  (String?, bool) _line(
    AppLocalizations l10n,
    SplitCalc? calc,
    List<_Who> people,
  ) {
    final total = _total;
    if (total == null || people.isEmpty || calc == null) return (null, false);
    final shares = calc.shares;
    if (shares == null) {
      return (
        l10n.splitsCustomMismatch(formatRupees(Paise(total), paise: true)),
        true,
      );
    }
    String money(int p) => formatRupees(Paise(p), paise: p % 100 != 0);
    final mine = shares[0];
    if (_plan.payerId != 'me') {
      return (
        mine > 0 ? l10n.splitOweLine(money(mine)) : l10n.splitNotInSplitLine,
        false,
      );
    }
    if (_plan.type != SplitType.equal) {
      return (l10n.splitGetBackLine(money(total - mine)), false);
    }
    final parts = [
      for (final s in shares)
        if (s > 0) s,
    ];
    return (
      l10n.splitEachLine(
        parts.length,
        money(parts.reduce((a, b) => a < b ? a : b)),
      ),
      false,
    );
  }

  Widget _form(
    BuildContext context, {
    required String? me,
    required Object? serverError,
    required List<Group> groups,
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
    final everyone = <_Who>[_Who('me', l10n.splitsYou, null), ...people];
    final howPeople = _howPeople(l10n, people);

    Widget chip(_Who who, bool selected, VoidCallback onTap) => FilterChip(
      avatar: PersonOrb(id: who.id, hue: who.hue, size: SplitsTokens.chipOrb),
      label: Text(who.name),
      selected: selected,
      onSelected: (_) => onTap(),
    );

    final Iterable<_Who> fincyPeople = directory.values.where(
      (w) => !w.pending,
    );

    final amountField = TextField(
      controller: _amount,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: l10n.splitsAmountLabel,
        prefixText: '₹ ',
      ),
      onChanged: (_) => setState(() {}),
    );

    final choosers = <Widget>[
      if (groups.isNotEmpty) ...[
        const SizedBox(height: Space.s24),
        SectionHeader(title: l10n.splitsPickGroup),
        const SizedBox(height: Space.s12),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            for (final g in groups)
              FilterChip(
                label: Text(g.name),
                selected: _groupId == g.id,
                onSelected: (on) => setState(() {
                  _groupId = on ? g.id : null;
                  _picked.removeWhere((id) => !id.startsWith(pendingIdPrefix));
                }),
              ),
          ],
        ),
      ],
      if (serverError != null) ...[
        const SizedBox(height: Space.s24),
        Text(
          l10n.splitsDeviceOnlyPeople,
          style: text.bodyMedium!.copyWith(color: colors.text2),
        ),
      ],
      const SizedBox(height: Space.s24),
      SectionHeader(title: l10n.splitsPickPeople),
      const SizedBox(height: Space.s12),
      Wrap(
        spacing: Space.s8,
        runSpacing: Space.s8,
        children: [
          if (waiting)
            for (var i = 0; i < 3; i++) const _ChipPlaceholder()
          else if (_groupId == null)
            for (final w in fincyPeople)
              chip(w, _picked.contains(w.id), () => _toggle(w.id))
          else if (groupMembers != null)
            for (final m in groupMembers)
              if (m.userId != me)
                chip(_Who(m.userId, m.name, m.orbHue), true, () {}),
          for (final m in state.members)
            if (_groupId != null &&
                state.inGroup(_groupId!).any((g) => g.id == m.id))
              chip(directory[m.id]!, true, () {})
            else
              chip(
                directory[m.id]!,
                _picked.contains(m.id),
                () => _toggle(m.id),
              ),
          ActionChip(
            avatar: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(l10n.splitsAddPerson),
            onPressed: () => setState(() => _adding = !_adding),
          ),
        ],
      ),
      if (_adding) ...[
        const SizedBox(height: Space.s12),
        FincyCard(
          padding: FincyCard.inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: l10n.splitsNameLabel),
              ),
              const SizedBox(height: Space.s12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l10n.splitsPhoneLabel,
                  helperText: l10n.splitsPhoneLocal,
                ),
              ),
              const SizedBox(height: Space.s12),
              FincyButton(
                label: l10n.splitsPersonSave,
                kind: FincyButtonKind.secondary,
                onPressed: _addPerson,
              ),
            ],
          ),
        ),
      ],
    ];

    final howRow = SplitHowRow(
      summary: splitHowSummary(l10n, _plan, howPeople),
      onTap: () => _openHow(howPeople),
    );
    // Below the form, so it never pushes the people out of reach.
    final serverNotice = serverError == null
        ? null
        : ServerPartNotice(error: serverError, onRetry: _retry);
    final save = _busy ? null : () => _save(people, me);

    if (_popup) {
      if (_how) {
        return FincyBottomSheet(
          child: SplitHow(
            total: total!,
            people: howPeople,
            plan: _plan,
            onDone: (plan) => setState(() {
              _plan = plan;
              _how = false;
            }),
            onBack: () => setState(() => _how = false),
          ),
        );
      }
      final (line, lineIsError) = _line(l10n, calc, people);
      final amount = formatRupees(
        Paise(total ?? 0),
        paise: (total ?? 0) % 100 != 0,
      );
      final payee = widget.args.payee;
      return FincyBottomSheet(
        pinned: SplitPinnedBar(
          line: line,
          lineIsError: lineIsError,
          error: _error,
          extra: _notConnected ? const NotConnectedNotice() : null,
          label: l10n.splitsSave,
          onSave: save,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SplitPopupHeader(
              title: payee == null || payee.isEmpty
                  ? l10n.splitsNewTitle
                  : l10n.splitPopupTitle(amount, payee),
              sourceLine: widget.args.sourceLine,
              editing: _editAmount,
              amountField: amountField,
              onEdit: () => setState(() => _editAmount = true),
              onClose: () => widget.onDone(SplitResult.cancelled),
            ),
            ...choosers,
            const SizedBox(height: Space.s16),
            howRow,
            if (serverNotice != null) ...[
              const SizedBox(height: Space.s16),
              serverNotice,
            ],
          ],
        ),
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
                  decoration: InputDecoration(labelText: l10n.splitsNoteLabel),
                ),
              ],
            ),
          ),
          ...choosers,
          const SizedBox(height: Space.s24),
          howRow,
          const SizedBox(height: Space.s12),
          FincyCard(
            child: Column(
              children: separated([
                for (var i = 0; i < everyone.length; i++)
                  OrbRow(
                    leading: PersonOrb(
                      id: i == 0 ? 'me' : everyone[i].id,
                      hue: everyone[i].hue,
                      size: SplitsTokens.rowOrb,
                    ),
                    title: everyone[i].name,
                    subtitle: i == 0
                        ? l10n.splitsPaidTheBill
                        : everyone[i].pending
                        ? l10n.splitsNotOnFincy
                        : l10n.splitsWillOweYou,
                    trailing: shares == null
                        ? null
                        : AmountText(Paise(shares[i])),
                  ),
              ]),
            ),
          ),
          if (serverNotice != null) ...[
            const SizedBox(height: Space.s24),
            serverNotice,
          ],
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (total != null && shares != null && people.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.splitsGetBack,
                    style: text.bodyLarge!.copyWith(color: colors.text2),
                  ),
                ),
                AmountText(
                  Paise(total - shares[0]),
                  sign: AmountSign.income,
                  size: AmountSize.large,
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
          ],
          if (total != null && shares == null && people.isNotEmpty) ...[
            Text(
              l10n.splitsCustomMismatch(
                formatRupees(Paise(total), paise: true),
              ),
              style: text.bodyMedium!.copyWith(color: colors.error),
            ),
            const SizedBox(height: Space.s8),
          ],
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
          const SizedBox(height: Space.s12),
          FincyButton(label: l10n.splitsSave, onPressed: save),
        ],
      ),
    );
  }
}

/// A chip-sized blank while the server's people load, so the form is drawn
/// at once and nothing jumps when they arrive.
class _ChipPlaceholder extends StatelessWidget {
  const _ChipPlaceholder();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: FincyCard(
      key: Key('split-chip-placeholder'),
      radius: Radii.pill,
      child: SizedBox(
        width: SplitsTokens.placeholderChipWidth,
        height: SplitsTokens.placeholderChipHeight,
      ),
    ),
  );
}

/// The free-plan wait inside the popup, the same 10 seconds as the countdown
/// page: hands back the ticket once counted, or null when the user gives up.
class _PopupWait extends StatelessWidget {
  const _PopupWait({required this.onResult, required this.onOpenApp});

  final ValueChanged<String?> onResult;
  final ValueChanged<String>? onOpenApp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final onOpenApp = this.onOpenApp;
    return TicketCountdown(
      builder:
          (
            context, {
            required ticket,
            required remaining,
            required failed,
            required reload,
          }) {
            if (failed) {
              return ErrorState(
                title: l10n.splitsWaitErrorTitle,
                message: l10n.splitsErrorMessage,
                actionLabel: l10n.splitsErrorRetry,
                onAction: reload,
                secondaryLabel: l10n.splitsNotNow,
                onSecondary: () => onResult(null),
              );
            }
            if (ticket == null) {
              return LoadingState(message: l10n.splitsWaitLoading);
            }
            return _Scrolling(
              children: [
                Semantics(
                  liveRegion: true,
                  label: l10n.splitsWaitSemantics(remaining),
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        DotDigits('$remaining'),
                        const SizedBox(height: Space.s8),
                        Text(
                          l10n.splitsWaitSeconds,
                          style: text.bodyMedium!.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.s24),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.splitsWaitTitle,
                    textAlign: TextAlign.center,
                    style: text.titleLarge,
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.splitsWaitBody,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge!.copyWith(color: colors.text2),
                ),
                const SizedBox(height: Space.s24),
                if (onOpenApp != null) ...[
                  FincyButton(
                    label: l10n.splitsGoUnlimited,
                    onPressed: () => onOpenApp(Routes.paywall),
                  ),
                  const SizedBox(height: Space.s12),
                ],
                FincyButton(
                  label: l10n.splitsSave,
                  kind: FincyButtonKind.secondary,
                  onPressed: remaining > 0 ? null : () => onResult(ticket),
                ),
                const SizedBox(height: Space.s12),
                FincyButton(
                  label: l10n.splitsNotNow,
                  kind: FincyButtonKind.secondary,
                  onPressed: () => onResult(null),
                ),
              ],
            );
          },
    );
  }
}

/// Popup content: a plain column, the sheet around it scrolls.
class _Scrolling extends StatelessWidget {
  const _Scrolling({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// The block inside the popup: the free daily splits are used up (402).
class _PopupLimit extends StatelessWidget {
  const _PopupLimit({required this.onOpenApp, required this.onNotNow});

  final ValueChanged<String>? onOpenApp;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final onOpenApp = this.onOpenApp;
    return _Scrolling(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.splitsLimitTitle,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.splitsLimitBody,
          textAlign: TextAlign.center,
          style: text.bodyLarge!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s24),
        if (onOpenApp != null) ...[
          FincyButton(
            label: l10n.splitsSeePremium,
            onPressed: () => onOpenApp(Routes.paywall),
          ),
          const SizedBox(height: Space.s12),
        ],
        FincyButton(
          label: l10n.splitsNotNow,
          kind: FincyButtonKind.secondary,
          onPressed: onNotNow,
        ),
      ],
    );
  }
}
