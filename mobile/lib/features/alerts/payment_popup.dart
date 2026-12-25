import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/categories.dart';
import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/popup_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../lock/app_lock.dart';
import '../sorting/question_when.dart';
import '../splits/split_form.dart';
import '../splits/split_form_popup.dart'
    show PopupBack, PopupBackScope, SplitFacePlaceholder, SplitPinnedBar;
import '../transaction/entry_display.dart';
import 'payment_alerts.dart';
import '../../widgets/silk_panel.dart';
import 'popup_category.dart';

/// What a payment notification's button asked for.
enum PopupAction { split, change }

/// The quick popup a payment notification opens: the split form or the compact
/// category picker for one payment, over whatever is underneath (Android: its
/// own translucent activity; iOS: over the current screen in the app).
///
/// Every way out (a saved answer, a failed unlock, a missing payment, a tap on
/// the area around the popup, Back) ends in [onClose]; only a saved answer
/// writes. After one it syncs the notifications (the handled payment's alert
/// goes), tells the app engine the ledger changed and says what was saved. A
/// category answer offers Undo and Done and closes by itself, except while a
/// screen reader is on; after a split the check mark (none under reduced
/// motion) closes at once. [onOpenApp] opens the app at a route (the
/// paywall, or just the app when nobody is signed in) and is the host's job to
/// follow with a close.
class PaymentPopup extends ConsumerStatefulWidget {
  const PaymentPopup({
    super.key,
    required this.txnId,
    required this.action,
    required this.onClose,
    this.paise,
    this.payee,
    this.onOpenApp,
  });

  final int txnId;
  final PopupAction action;

  /// The notification's own amount and payee: the header while the ledger
  /// opens. Null when the intent did not carry them.
  final int? paise;
  final String? payee;
  final VoidCallback onClose;
  final ValueChanged<String>? onOpenApp;

  @override
  ConsumerState<PaymentPopup> createState() => _PaymentPopupState();
}

enum _Stage { opening, signedOut, ready, saved }

class _PaymentPopupState extends ConsumerState<PaymentPopup> {
  _Stage _stage = _Stage.opening;
  TodayPayment? _payment;
  bool _always = true;
  bool _busy = false;

  /// The category that did not save, kept for "Try again".
  ({String category, bool always})? _unsaved;

  /// The category that did save.
  String? _picked;

  /// What the save changed, to put back on Undo.
  AnswerState? _before;
  bool _undoFailed = false;
  Timer? _closing;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  /// Closes once, whatever asks first.
  void _close() {
    if (_closed) return;
    _closed = true;
    widget.onClose();
  }

  Future<void> _open() async {
    // Changing data behind the app lock needs the owner first.
    if (ref.read(appLockProvider)) {
      final reason = ref.read(popupUnlockReasonProvider);
      final result = await ref.read(authenticatorProvider).authenticate(reason);
      if (result != UnlockResult.success) return _close();
    }
    if (!mounted) return;
    final auth = ref.read(authStateProvider);
    // Locked is the lock just passed above; headless-like states never get here.
    if (auth is! Ready && auth is! Locked) {
      setState(() => _stage = _Stage.signedOut);
      return;
    }
    TodayPayment? payment;
    try {
      payment = await ref
          .read(engineProvider)
          .paymentById(widget.txnId, now: ref.read(clockSourceProvider));
    } on Object {
      payment = null;
    }
    if (!mounted) return;
    // A payment that does not exist (deleted, wrong id) closes quietly.
    if (payment == null) return _close();
    setState(() {
      _payment = payment;
      _always = payment!.question.rulePattern != null;
      _stage = _Stage.ready;
    });
  }

  Future<void> _answer(String category, bool always) async {
    if (_busy) return;
    final q = _payment!.question;
    final pattern = q.rulePattern;
    final engine = ref.read(engineProvider);
    setState(() {
      _busy = true;
      _unsaved = null;
    });
    try {
      _before = await engine.captureAnswer(
        q.shown.id,
        pattern: always ? pattern : null,
      );
      if (always && pattern != null) {
        await engine.upsertRule(pattern, category, handledTxnId: q.shown.id);
      } else {
        await engine.setCategory(q.shown.id, category);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _unsaved = (category: category, always: always);
        });
      }
      return;
    }
    _picked = category;
    await _saved();
  }

  /// The write is in: update the notifications and the app, say so, close.
  Future<void> _saved() async {
    await _announce();
    if (!mounted) return;
    // A split has nothing to undo here: its check goes by itself.
    final undoable = _picked != null;
    final reader = MediaQuery.accessibleNavigationOf(context);
    if (!undoable && MediaQuery.disableAnimationsOf(context)) return _close();
    setState(() {
      _stage = _Stage.saved;
      _busy = false;
    });
    // A screen reader needs the time to reach Undo, so it closes itself.
    if (undoable && reader) return;
    _closing = Timer(
      undoable ? ShellTokens.snackActionDuration : FincyDurations.l,
      _close,
    );
  }

  /// Tells the notifications and the app. A failure never keeps the popup
  /// open: the write is done, and the next catch-up repairs both.
  Future<void> _announce() async {
    try {
      await ref.read(paymentAlertsProvider).sync();
    } on Object {
      // See above.
    }
    try {
      await ref.read(hostApiProvider).ledgerChangedElsewhere();
    } on Object {
      // See above.
    }
  }

  /// Puts back what the answer changed, and asks again.
  Future<void> _undo() async {
    if (_busy) return;
    _closing?.cancel();
    setState(() {
      _busy = true;
      _undoFailed = false;
    });
    try {
      await ref.read(engineProvider).restoreAnswer(_before!);
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _undoFailed = true;
        });
      }
      return;
    }
    await _announce();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _picked = null;
      _stage = _Stage.ready;
    });
  }

  void _openApp(String route) {
    widget.onOpenApp?.call(route);
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return PopupFrame(onClose: _close, child: _body(context, l10n, colors));
  }

  Widget _body(BuildContext context, AppLocalizations l10n, FincyColors c) {
    switch (_stage) {
      case _Stage.opening:
        // The same panel as the picker's, so its height glides to it.
        if (widget.action == PopupAction.change) {
          return const _Panel(child: _RowPlaceholders());
        }
        return PopupShellSheet(
          action: widget.action,
          paise: widget.paise,
          payee: widget.payee,
        );
      case _Stage.signedOut:
        final split = widget.action == PopupAction.split;
        return _Panel(
          child: _SignedOut(
            message: split ? l10n.popupSignInToSplit : l10n.popupSignInToChange,
            why: split ? l10n.popupSignInWhy : null,
            onOpen: () => _openApp(Routes.home),
            onNotNow: _close,
          ),
        );
      case _Stage.saved:
        return _Panel(child: _savedPanel(l10n, c));
      case _Stage.ready:
        return widget.action == PopupAction.split
            ? SplitForm(
                args: _splitArgs(l10n),
                host: SplitFormHost.popup,
                onOpenApp: _openApp,
                onDone: (result) =>
                    result == SplitResult.cancelled ? _close() : _saved(),
              )
            : _change(context, l10n);
    }
  }

  SplitNewArgs _splitArgs(AppLocalizations l10n) {
    final e = _payment!.entry;
    final payee = e.payeeLabelText(l10n);
    // The same meta line as the Today card.
    final when = questionWhen(
      l10n,
      e.occurredAt,
      ref.read(clockSourceProvider)(),
    );
    return SplitNewArgs(
      paise: e.paidAmount.value,
      note: payee,
      txnId: e.id,
      occurredOn: istDay(e.occurredAt),
      payee: payee,
      sourceLine: paymentSubLine(l10n, e, when),
    );
  }

  String _amount(Paise amount) =>
      formatRupees(amount, paise: amount.value % 100 != 0);

  /// The check and what was saved, with Undo and Done.
  Widget _savedPanel(AppLocalizations l10n, FincyColors c) {
    final picked = _picked;
    final shown = _payment!.entry;
    final title = picked == null
        ? l10n.popupDone
        : l10n.popupSavedAs(categoryLabel(l10n, picked));
    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: PopupTokens.checkSize,
                color: c.text,
              ),
              const SizedBox(width: Space.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge!.copyWith(color: c.text),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      l10n.popupSavedLine(
                        AmountMask.of(context)
                            ? maskedAmount
                            : _amount(shown.paidAmount),
                        shown.payeeLabelText(l10n),
                      ),
                      style: FincyType.p.copyWith(color: c.soft),
                    ),
                  ],
                ),
              ),
              if (picked != null)
                FincyButton(
                  key: const ValueKey('popup-undo'),
                  label: l10n.justPaidUndo,
                  kind: FincyButtonKind.text,
                  expand: false,
                  onPressed: _undo,
                ),
            ],
          ),
          Reveal(
            child: _undoFailed
                ? Padding(
                    padding: const EdgeInsets.only(top: Space.s8),
                    child: Text(
                      l10n.profileActionFailed,
                      style: FincyType.p.copyWith(color: c.soft),
                    ),
                  )
                : null,
          ),
          if (picked != null) ...[
            const SizedBox(height: Space.s16),
            FincyButton(label: l10n.popupDone, onPressed: _close),
          ],
        ],
      ),
    );
  }

  Widget _change(BuildContext context, AppLocalizations l10n) {
    final q = _payment!.question;
    final unsaved = _unsaved;
    if (unsaved != null) {
      return _Panel(
        child: _SaveFailed(
          answer: categoryLabel(l10n, unsaved.category),
          amount: AmountMask.of(context)
              ? maskedAmount
              : _amount(q.shown.amount),
          onRetry: () => unawaited(_answer(unsaved.category, unsaved.always)),
          onClose: _close,
        ),
      );
    }
    return _Panel(
      child: PopupCategory(
        question: q,
        now: ref.read(clockSourceProvider)(),
        always: _always,
        onScope: (v) => setState(() => _always = v),
        onClose: _close,
        onOpen: () => _openApp(Routes.txn(q.shown.id)),
        onAnswer: _answer,
      ),
    );
  }
}

/// The answer that did not save, on the card that asks.
class _SaveFailed extends StatelessWidget {
  const _SaveFailed({
    required this.answer,
    required this.amount,
    required this.onRetry,
    required this.onClose,
  });

  final String answer;
  final String amount;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Column(
      key: const ValueKey('popup-failed'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: SilkPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.popupFailedTitle,
                  style: FincyType.askTitle.copyWith(color: colors.askInk),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.popupFailedBody(answer, amount),
                  style: FincyType.p.copyWith(color: colors.askSoft),
                ),
                const SizedBox(height: Space.s16),
                AskingButton(
                  label: l10n.stateRetry,
                  filled: true,
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          label: l10n.popupClose,
          kind: FincyButtonKind.text,
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// The popup's frame: the scrim (a tap on it closes), the sheet at the bottom
/// (a tap on it does not), Back closes (a split on a later step goes back one
/// first). Shared by [PaymentPopup] and the [PopupShell] drawn before the
/// ledger opens, so the two look the same.
class PopupFrame extends StatefulWidget {
  const PopupFrame({super.key, required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  State<PopupFrame> createState() => _PopupFrameState();
}

class _PopupFrameState extends State<PopupFrame> {
  final _back = PopupBack();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) (_back.step ?? widget.onClose)();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                button: true,
                label: l10n.popupClose,
                child: GestureDetector(
                  key: const ValueKey('popup-scrim'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: ColoredBox(
                    color: Theme.of(
                      context,
                    ).colorScheme.scrim.withValues(alpha: Opacities.scrim),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Sizes.maxContentWidth,
                  maxHeight:
                      MediaQuery.sizeOf(context).height *
                      PopupTokens.maxHeightFraction,
                ),
                // Taps on the popup itself never reach the scrim.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  // Swiping a sheet down closes the popup like the scrim.
                  child: FincySheetDismiss(
                    onDismiss: widget.onClose,
                    child: PopupBackScope(back: _back, child: widget.child),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The popup before the encrypted ledger has opened (and so before any
/// provider exists): the sheet with the notification's own amount and payee.
class PopupShell extends StatelessWidget {
  const PopupShell({
    super.key,
    required this.action,
    required this.paise,
    required this.payee,
    required this.onClose,
  });

  final PopupAction action;
  final int? paise;
  final String? payee;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => PopupFrame(
    onClose: onClose,
    child: PopupShellSheet(action: action, paise: paise, payee: payee),
  );
}

/// The sheet of the opening stage, with no text loader: the split's header
/// (none without the notification's amount and payee), three blank chips and a
/// disabled Save split; the change's two blank rows.
class PopupShellSheet extends StatelessWidget {
  const PopupShellSheet({
    super.key,
    required this.action,
    required this.paise,
    required this.payee,
  });

  final PopupAction action;
  final int? paise;
  final String? payee;

  @override
  Widget build(BuildContext context) {
    if (action == PopupAction.change) {
      return const FincyBottomSheet(child: _RowPlaceholders());
    }
    final l10n = AppLocalizations.of(context);
    final amount = paise;
    final name = payee;
    return FincyBottomSheet(
      pinned: SplitPinnedBar(
        line: null,
        lineIsError: false,
        error: null,
        label: l10n.splitsSave,
        onSave: null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (amount != null && name != null) ...[
            Semantics(
              header: true,
              child: Text(
                // The same amount text as the real sheet's header.
                l10n.splitPopupTitle(
                  formatRupees(Paise(amount), paise: amount % 100 != 0),
                  name,
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: Space.s16),
          ],
          const Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              SplitFacePlaceholder(),
              SplitFacePlaceholder(),
              SplitFacePlaceholder(),
            ],
          ),
        ],
      ),
    );
  }
}

/// The change popup's two blank rows while the ledger opens.
class _RowPlaceholders extends StatelessWidget {
  const _RowPlaceholders();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < 2; i++) ...[
        if (i > 0) const SizedBox(height: Space.s12),
        const ExcludeSemantics(
          child: FincyCard(
            key: ValueKey('popup-row-placeholder'),
            child: SizedBox(height: Space.s48, width: double.infinity),
          ),
        ),
      ],
    ],
  );
}

/// What the unlock prompt says, from the same localisations as the widgets.
/// Read without a context: the popup asks before its first frame.
final popupUnlockReasonProvider = Provider<String>(
  (ref) => ref.watch(alertLocalizationsProvider).popupUnlockReason,
);

/// The popup's surface: the sheet look of every Fincy sheet, scrollable.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FincyBottomSheet(
    // One stage fades into the next.
    child: Morph(
      child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child),
    ),
  );
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({
    required this.message,
    required this.onOpen,
    required this.onNotNow,
    this.why,
  });

  final String message;
  final String? why;
  final VoidCallback onOpen;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final why = this.why;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopupSilk(
          children: [
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Icon(Icons.group_outlined),
            ),
            const SizedBox(height: Space.s16),
            Semantics(
              header: true,
              child: Text(
                message,
                style: FincyType.say26.copyWith(color: Pigments.onBrass),
              ),
            ),
            if (why != null) ...[
              const SizedBox(height: Space.s8),
              Text(why, style: FincyType.p.copyWith(color: Pigments.onBrass)),
            ],
          ],
        ),
        const SizedBox(height: Space.s16),
        FincyButton(label: l10n.popupOpenFincy, onPressed: onOpen),
        const SizedBox(height: Space.s4),
        FincyButton(
          label: l10n.disclosureNotNow,
          kind: FincyButtonKind.text,
          onPressed: onNotNow,
        ),
      ],
    );
  }
}
