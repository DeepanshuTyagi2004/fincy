import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/popup_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../lock/app_lock.dart';
import '../sorting/compact_category_back.dart';
import '../sorting/question_when.dart';
import '../splits/split_form.dart';
import '../splits/split_form_popup.dart'
    show SplitChipPlaceholder, SplitPinnedBar;
import '../transaction/entry_display.dart';
import 'payment_alerts.dart';

/// What a payment notification's button asked for.
enum PopupAction { split, change }

/// The quick popup a payment notification opens: the split form or the compact
/// category picker for one payment, over whatever is underneath (Android: its
/// own translucent activity; iOS: over the current screen in the app).
///
/// Every way out (a saved answer, a failed unlock, a missing payment, a tap on
/// the area around the popup, Back) ends in [onClose]; only a saved answer
/// writes. After one it syncs the notifications (the handled payment's alert
/// goes), tells the app engine the ledger changed, shows a check mark (none
/// under reduced motion) and closes. [onOpenApp] opens the app at a route (the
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
  bool _failed = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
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
      _failed = false;
    });
    try {
      if (always && pattern != null) {
        await engine.upsertRule(pattern, category, handledTxnId: q.shown.id);
      } else {
        await engine.setCategory(q.shown.id, category);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    await _saved();
  }

  /// The write is in: update the notifications and the app, show the check,
  /// close. A failure of the first two never keeps the popup open: the answer
  /// is saved, and the next catch-up repairs both.
  Future<void> _saved() async {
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
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) return _close();
    setState(() => _stage = _Stage.saved);
    await Future<void>.delayed(FincyDurations.l);
    _close();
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
        return PopupShellSheet(
          action: widget.action,
          paise: widget.paise,
          payee: widget.payee,
        );
      case _Stage.signedOut:
        return _Panel(
          child: _SignedOut(
            message: widget.action == PopupAction.split
                ? l10n.popupSignInToSplit
                : l10n.popupSignInToChange,
            onOpen: () => _openApp(Routes.home),
          ),
        );
      case _Stage.saved:
        return _Panel(
          child: Semantics(
            label: l10n.popupDone,
            child: Center(
              child: Icon(
                Icons.check_circle_rounded,
                size: PopupTokens.checkSize,
                color: c.accent,
              ),
            ),
          ),
        );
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
      sourceLine: l10n.justPaidSubLine(e.bank, e.methodLabel(l10n), when),
    );
  }

  Widget _change(BuildContext context, AppLocalizations l10n) {
    final q = _payment!.question;
    return _Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CompactCategoryBack(
            question: q,
            now: ref.read(clockSourceProvider)(),
            always: _always,
            onScope: (v) => setState(() => _always = v),
            // The popup has no card behind the back: leaving closes it.
            onBack: _close,
            onAnswer: _answer,
          ),
          if (_failed) ...[
            const SizedBox(height: Space.s12),
            Text(
              l10n.popupSaveFailed,
              key: const ValueKey('popup-failed'),
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.fincyColors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The popup's frame: the scrim (a tap on it closes), the sheet at the bottom
/// (a tap on it does not), Back closes. Shared by [PaymentPopup] and the
/// [PopupShell] drawn before the ledger opens, so the two look the same.
class PopupFrame extends StatelessWidget {
  const PopupFrame({super.key, required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onClose();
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
                  onTap: onClose,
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
                  child: FincySheetDismiss(onDismiss: onClose, child: child),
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
      return FincyBottomSheet(
        child: Column(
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
        ),
      );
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
              SplitChipPlaceholder(),
              SplitChipPlaceholder(),
              SplitChipPlaceholder(),
            ],
          ),
        ],
      ),
    );
  }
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
  Widget build(BuildContext context) => FincyBottomSheet(child: child);
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.message, required this.onOpen});

  final String message;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: Space.s24),
        FincyButton(label: l10n.popupOpenFincy, onPressed: onOpen),
      ],
    );
  }
}
