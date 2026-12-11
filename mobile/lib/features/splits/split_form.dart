import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show HandledHow, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../../app/format.dart';
import 'pending_people.dart';
import 'split_math.dart';
import 'split_snapshot.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';
import '../../widgets/fincy_segmented.dart';

/// What the new-split screen starts with: a payment to split, or a group.
class SplitNewArgs {
  const SplitNewArgs({this.paise, this.note, this.groupId, this.txnId});

  final int? paise;
  final String? note;
  final String? groupId;

  /// The payment being split, when the split starts from a Just paid card.
  final int? txnId;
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
/// screens; a popup has no room to push them and shows them inside itself.
enum SplitFormHost { page, popup }

/// The body of the split screen: amount, who shares it, equally or by custom
/// amounts. The user always paid. Fincy users go to `POST /v1/splits`; a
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
  final _custom = <String, TextEditingController>{};
  final _picked = <String>[];
  late String? _groupId = widget.args.groupId;
  bool _isCustom = false;
  bool _adding = false;
  bool _busy = false;
  String? _error;
  bool _notConnected = false;

  /// The group detail last handed to the saved copy.
  GroupDetail? _remembered;

  /// Popup only: the countdown is running inside the form (it completes with
  /// the ticket, or null when the user gives up) ...
  Completer<String?>? _wait;

  /// ... or the free splits are used up.
  bool _limited = false;

  @override
  void dispose() {
    for (final c in [_amount, _note, _name, _phone, ..._custom.values]) {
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

  List<int>? _shares(List<_Who> people) {
    final total = _total;
    if (total == null) return null;
    final count = people.length + 1;
    if (!_isCustom) return equalShares(total, count);
    final shares = [
      for (final id in ['me', for (final p in people) p.id])
        parsePaise(_custom[id]?.text ?? '') ?? 0,
    ];
    return shares.fold(0, (a, b) => a + b) == total ? shares : null;
  }

  void _resetCustom(List<_Who> people) {
    final total = _total;
    final ids = ['me', for (final p in people) p.id];
    final equal = total == null ? null : equalShares(total, ids.length);
    for (var i = 0; i < ids.length; i++) {
      (_custom[ids[i]] ??= TextEditingController()).text = equal == null
          ? ''
          : paiseToInput(equal[i]);
    }
  }

  void _toggle(String id, List<_Who> Function() people) {
    setState(() {
      _picked.contains(id) ? _picked.remove(id) : _picked.add(id);
      if (_isCustom) _resetCustom(people());
    });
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

  /// [me] is null when the server's part could not be loaded: then only people
  /// not on Fincy can be picked and nothing goes to the server.
  Future<void> _save(List<_Who> people, String? me) async {
    final l10n = AppLocalizations.of(context);
    final total = _total;
    if (total == null) return setState(() => _error = l10n.splitsNeedAmount);
    if (people.isEmpty) return setState(() => _error = l10n.splitsNeedPeople);
    final shares = _shares(people);
    if (shares == null) {
      return setState(
        () => _error = l10n.splitsCustomMismatch(
          formatRupees(Paise(total), paise: true),
        ),
      );
    }
    final everyone = ['me', for (final p in people) p.id];
    final allLocal = people.every((p) => p.pending);
    final server = <Share>[];
    final local = <PendingEntry>[];
    final note = _note.text.trim();
    for (var i = 0; i < everyone.length; i++) {
      final who = i == 0 ? null : people[i - 1];
      if (who != null && who.pending) {
        if (shares[i] > 0) {
          local.add(
            PendingEntry(
              memberId: who.id,
              paise: shares[i],
              note: note.isEmpty ? null : note,
              at: ref.read(nowProvider),
            ),
          );
        }
      } else if (!allLocal) {
        server.add(Share(userId: who?.id ?? me!, paise: shares[i]));
      }
    }
    // The server never sees a person not on Fincy: it gets the bill without
    // their share.
    final sent = server.fold(0, (a, s) => a + s.paise);

    SplitRequest request([String? ticket]) => SplitRequest(
      groupId: _groupId,
      paise: sent,
      note: note,
      payerUserId: me!,
      shares: server,
      ticket: ticket,
    );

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
      var outcome = allLocal
          ? const SplitSaved()
          : await repo.createSplit(request());
      if (outcome is SplitNeedsCountdown) {
        if (!mounted) return;
        final ticket = await _waitForTicket();
        if (!mounted) return;
        if (ticket == null) {
          setState(() => _busy = false);
          // The popup has nothing behind the wait to go back to.
          if (widget.host == SplitFormHost.popup) {
            widget.onDone(SplitResult.cancelled);
          }
          return;
        }
        outcome = await repo.createSplit(request(ticket));
      }
      switch (outcome) {
        case SplitSaved():
          await ref.read(pendingPeopleProvider.notifier).addEntries(local);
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
              allLocal ? SplitResult.savedLocal : SplitResult.saved,
            );
          }
        case SplitLimitReached():
          if (!mounted) return;
          setState(() => _busy = false);
          if (widget.host == SplitFormHost.popup) {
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
      if (mounted) {
        setState(() {
          _busy = false;
          _notConnected = isNotConnected(e);
          _error = _notConnected ? null : l10n.splitsSaveFailed;
        });
      }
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
    if (_picked.length == before) return;
    setState(() {
      _custom.clear();
      _isCustom = false;
    });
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

    // The saved copy may have no `me`: then only the device's people.
    final loaded = data.value;
    final serverError = loaded?.meId == null ? loaded?.error : null;
    final groupError = group?.error;
    final members = group?.value?.members ?? loaded?.groupMembers[_groupId];
    final Widget body;
    if (_wait case final wait?) {
      body = _PopupWait(onResult: wait.complete, onOpenApp: widget.onOpenApp);
    } else if (_limited) {
      body = _PopupLimit(
        onOpenApp: widget.onOpenApp,
        onNotNow: () => setState(() => _limited = false),
      );
    } else if (!pending.hasValue) {
      body = pending.hasError
          ? ErrorState(
              title: l10n.splitsErrorTitle,
              message: l10n.splitsErrorMessage,
              actionLabel: l10n.splitsErrorRetry,
              onAction: () => ref.invalidate(pendingPeopleProvider),
            )
          : LoadingState(message: l10n.splitsLoading);
    } else if (_groupId != null &&
        members == null &&
        (serverError ?? groupError) != null) {
      // A group's split needs the group: no device-only form for it.
      body = networkErrorStateFor(
        (serverError ?? groupError)!,
        onRetry: _retry,
        fallbackTitle: l10n.splitsErrorTitle,
        fallbackMessage: l10n.splitsErrorMessage,
      );
    } else {
      final state = pending.requireValue;
      final directory = <String, _Who>{
        for (final m in loaded?.people ?? const <Member>[])
          m.userId: _Who(m.userId, m.name, m.orbHue),
        for (final m in state.members)
          m.id: _Who(m.id, m.name, null, pending: true),
      };
      final me = loaded?.meId;
      final people = _participants(directory, members, me, state);
      body = _form(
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

    return body;
  }

  /// The 409 wait: a screen in the page, inside the form in the popup.
  Future<String?> _waitForTicket() {
    if (widget.host == SplitFormHost.page) {
      return context.push<String>(Routes.splitWait);
    }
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
    final shares = _shares(people);
    final everyone = <_Who>[_Who('me', l10n.splitsYou, null), ...people];
    List<_Who> peopleNow() => _participants(directory, groupMembers, me, state);

    Widget chip(_Who who, bool selected, VoidCallback onTap) => FilterChip(
      avatar: PersonOrb(id: who.id, hue: who.hue, size: SplitsTokens.chipOrb),
      label: Text(who.name),
      selected: selected,
      onSelected: (_) => onTap(),
    );

    final Iterable<_Who> fincyPeople = directory.values.where(
      (w) => !w.pending,
    );

    return PinnedBody(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FincyCard(
            padding: FincyCard.inset,
            child: Column(
              children: [
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.splitsAmountLabel,
                    prefixText: '₹ ',
                  ),
                  onChanged: (_) => setState(() {
                    if (_isCustom) _resetCustom(people);
                  }),
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _note,
                  decoration: InputDecoration(labelText: l10n.splitsNoteLabel),
                ),
              ],
            ),
          ),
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
                      _picked.removeWhere(
                        (id) => !id.startsWith(pendingIdPrefix),
                      );
                      _custom.clear();
                      _isCustom = false;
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
                  chip(
                    w,
                    _picked.contains(w.id),
                    () => _toggle(w.id, peopleNow),
                  )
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
                    () => _toggle(m.id, peopleNow),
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
                    decoration: InputDecoration(
                      labelText: l10n.splitsNameLabel,
                    ),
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
          const SizedBox(height: Space.s24),
          FincySegmented(
            keyPrefix: 'split-mode',
            labels: [l10n.splitsEqually, l10n.splitsCustom],
            selected: _isCustom ? 1 : 0,
            onChanged: (i) => setState(() {
              final custom = i == 1;
              if (custom == _isCustom) return;
              _isCustom = custom;
              if (_isCustom) _resetCustom(people);
            }),
          ),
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
                    trailing: _isCustom
                        ? Semantics(
                            label: l10n.splitsShareLabel(everyone[i].name),
                            child: TextField(
                              controller: _custom[everyone[i].id] ??=
                                  TextEditingController(),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                prefixText: '₹ ',
                              ),
                            ),
                          )
                        : (total == null || shares == null)
                        ? null
                        : AmountText(Paise(shares[i])),
                  ),
              ]),
            ),
          ),
          // Below the form, so it never pushes the people out of reach.
          if (serverError != null) ...[
            const SizedBox(height: Space.s24),
            ServerPartNotice(error: serverError, onRetry: _retry),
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
          if (_isCustom && total != null && shares == null) ...[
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
          FincyButton(
            label: l10n.splitsSave,
            onPressed: _busy ? null : () => _save(people, me),
          ),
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

/// Popup content that centres when short and scrolls when large text or a
/// small phone outgrows it.
class _Scrolling extends StatelessWidget {
  const _Scrolling({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.all(Space.screen),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: box.maxHeight - 2 * Space.screen,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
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
