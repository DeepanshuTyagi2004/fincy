import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../lock/app_lock.dart';
import 'pending_settle.dart';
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
          ? _Gone(
              id: id,
              child: EmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.splitsNotFoundTitle,
                message: l10n.splitsNotFoundMessage,
              ),
            )
          : _Form(person: view, groupId: groupId),
    );
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(
            title: person.value == null
                ? l10n.splitsSettleUp
                : l10n.splitsSettleTitle(firstName(person.value!.name)),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// The person is gone (settled to zero, or never there): a "Did you pay?"
/// kept for them can never be asked, so it is dropped instead of reopening
/// this page at every start.
class _Gone extends ConsumerStatefulWidget {
  const _Gone({required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  ConsumerState<_Gone> createState() => _GoneState();
}

class _GoneState extends ConsumerState<_Gone> {
  @override
  void initState() {
    super.initState();
    unawaited(_drop());
  }

  Future<void> _drop() async {
    final store = PendingSettleStore(ref.read(keyStoreProvider));
    final pending = await store.read();
    if (pending?.personId == widget.id) await store.clear();
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
  bool _notConnected = false;

  @override
  void initState() {
    super.initState();
    // Back from a lock or a restart while the UPI app was open: the question
    // that was pending for this person is asked again.
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumeQuestion());
  }

  Future<void> _resumeQuestion() async {
    final pending = await PendingSettleStore(ref.read(keyStoreProvider)).read();
    if (!mounted || pending == null || pending.personId != widget.person.id) {
      return;
    }
    setState(() => _busy = true);
    await _askPaid(pending.paise);
  }

  /// A recording that failed: only it can be retried, so the UPI app is never
  /// opened a second time for the same payment.
  ({int paise, bool paid})? _retry;

  @override
  void dispose() {
    _amount.dispose();
    _upiId.dispose();
    super.dispose();
  }

  bool get _iOwe => widget.person.net < 0;

  bool get _vpaOk => isValidVpa(_upiId.text.trim());

  /// Records the settlement, then goes back. [paid]: the user paid them.
  Future<void> _record(int paise, {required bool paid}) async {
    final person = widget.person;
    setState(() {
      _busy = true;
      _error = null;
      _notConnected = false;
    });
    try {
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
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _notConnected = isNotConnected(e);
          // Not retried: the server will refuse this person again.
          _retry = _notConnected ? null : (paise: paise, paid: paid);
          _error = _notConnected
              ? null
              : AppLocalizations.of(context).splitsSettleFailed;
        });
      }
    }
  }

  int? _validAmount() {
    final paise = parsePaise(_amount.text);
    if (paise == null) {
      setState(() => _error = AppLocalizations.of(context).splitsAmountInvalid);
    }
    return paise;
  }

  Future<void> _recordTapped({required bool paid}) async {
    final paise = _validAmount();
    if (paise != null) await _record(paise, paid: paid);
  }

  /// Opens the UPI app, then asks whether the payment went through: opening
  /// an app proves nothing about the payment.
  Future<void> _payViaUpi() async {
    final l10n = AppLocalizations.of(context);
    final paise = _validAmount();
    if (paise == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // The app lock stays off while the UPI app is open, and the question is
    // kept on the phone until it is answered.
    final lock = ref.read(lockSuspendedProvider.notifier);
    final store = PendingSettleStore(ref.read(keyStoreProvider));
    await store.write(
      PendingSettle(
        personId: widget.person.id,
        name: widget.person.name,
        paise: paise,
        groupId: widget.groupId,
      ),
    );
    lock.suspend(true);
    var opened = false;
    try {
      opened = await ref.read(urlOpenerProvider)(
        upiPayUri(
          paise: paise,
          vpa: _upiId.text.trim(),
          payeeName: widget.person.name,
          note: l10n.splitsUpiNote,
        ),
      );
    } on Object {
      // A platform error means no app could take the link.
    }
    if (!opened) {
      lock.suspend(false);
      await store.clear();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.splitsNoUpiApp;
      });
      return;
    }
    if (!mounted) {
      // The question stays stored; Home asks it when the app is next opened.
      lock.suspend(false);
      return;
    }
    await _askPaid(paise);
  }

  /// Asks whether the payment went through; the answer ends the pending
  /// question and the lock suspension.
  Future<void> _askPaid(int paise) async {
    final lock = ref.read(lockSuspendedProvider.notifier);
    final store = PendingSettleStore(ref.read(keyStoreProvider));
    final paid = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PaidDialog(
        amount: formatRupees(Paise(paise), paise: true),
        name: widget.person.name,
      ),
    );
    lock.suspend(false);
    await store.clear();
    if (!mounted) return;
    if (paid == true) {
      await _record(paise, paid: true);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final person = widget.person;
    final net = person.net;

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
                    _iOwe ? l10n.splitsPaying : l10n.splitsReceiving,
                    style: text.bodyMedium!.copyWith(color: colors.text2),
                  ),
                  AmountText(
                    Paise(typed),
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
                  child: PersonOrb(id: 'me', size: SplitsTokens.ringOrb),
                ),
              ],
            ),
          ),
          // Clear of the node travelling on the outer ring.
          const SizedBox(height: Space.s16),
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
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassPanel(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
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
                if (_iOwe) ...[
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: _upiId,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.splitsUpiId,
                      helperText: _vpaOk ? null : l10n.splitsUpiHint,
                      helperMaxLines: 3,
                    ),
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
          if (_notConnected) ...[
            const SizedBox(height: Space.s12),
            const NotConnectedNotice(),
          ],
          const SizedBox(height: Space.s16),
          if (_retry != null)
            FincyButton(
              label: l10n.splitsErrorRetry,
              onPressed: _busy
                  ? null
                  : () => _record(_retry!.paise, paid: _retry!.paid),
            )
          else if (_iOwe) ...[
            FincyButton(
              label: l10n.splitsPayUpi,
              icon: Icons.open_in_new_rounded,
              onPressed: _busy || !_vpaOk ? null : _payViaUpi,
            ),
            const SizedBox(height: Space.s12),
            FincyButton(
              label: l10n.splitsRecordPaid,
              kind: FincyButtonKind.secondary,
              onPressed: _busy ? null : () => _recordTapped(paid: true),
            ),
          ] else
            FincyButton(
              label: l10n.splitsRecordReceived,
              onPressed: _busy ? null : () => _recordTapped(paid: false),
            ),
        ],
      ),
    );
  }
}

/// "Did you pay X to the person?" once the UPI app has been opened.
class _PaidDialog extends StatelessWidget {
  const _PaidDialog({required this.amount, required this.name});

  final String amount;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.splitsPaidConfirmTitle(amount, name),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Space.s24),
            ButtonPair(
              secondary: FincyButton(
                label: l10n.splitsPaidNo,
                kind: FincyButtonKind.secondary,
                onPressed: () => Navigator.pop(context, false),
              ),
              primary: FincyButton(
                label: l10n.splitsPaidYes,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
