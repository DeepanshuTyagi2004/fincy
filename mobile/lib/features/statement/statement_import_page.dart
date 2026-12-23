import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/silk.dart';
import '../../widgets/states.dart';
import '../auth/auth_widgets.dart';
import '../shell/fincy_snack.dart';
import 'statement_pdf.dart';

enum _Phase { pick, reading, preview, importing, scan, unreadable }

/// Adds the payments a bank statement PDF has and Fincy lacks. The PDF is
/// read on the phone; its text and the password live only in this page's
/// state, and never reach a log, the database or the network.
class StatementImportPage extends ConsumerStatefulWidget {
  const StatementImportPage({super.key});

  @override
  ConsumerState<StatementImportPage> createState() =>
      _StatementImportPageState();
}

class _StatementImportPageState extends ConsumerState<StatementImportPage> {
  /// The account's last 4 digits, or empty for any account.
  String _account = '';
  _Phase _phase = _Phase.pick;
  StatementReading? _reading;
  BankInfo? _bank;
  StatementPreview? _preview;

  /// The last preview could not be worked out.
  bool _previewFailed = false;

  /// Counts the previews asked for, so a slow one never shows over a newer.
  int _asked = 0;

  Future<void> _choose() async {
    final path = await ref.read(statementFilePickerProvider)();
    if (path == null || !mounted) return;
    setState(() => _phase = _Phase.reading);
    final StatementReading? reading;
    try {
      final pages = await ref
          .read(statementPdfProvider)
          .pagesOf(path, password: _askPassword);
      reading = pages.every((p) => p.trim().isEmpty)
          ? null
          : ref.read(engineProvider).readStatementPages(pages);
    } on Object catch (error) {
      if (!mounted) return;
      return setState(
        () => _phase = error == StatementPdfError.cancelled
            ? _Phase.pick
            : _Phase.unreadable,
      );
    }
    if (!mounted) return;
    final engine = ref.read(engineProvider);
    if (reading == null) return setState(() => _phase = _Phase.scan);
    if (!reading.readable) return setState(() => _phase = _Phase.unreadable);
    _reading = reading;
    _bank = [
      for (final b in engine.supportedBanks)
        if (b.id == reading.bankId) b,
    ].firstOrNull;
    _account = reading.accountLast4 ?? '';
    _preview = null;
    _previewFailed = false;
    setState(() => _phase = _Phase.preview);
    unawaited(_refresh());
  }

  Future<String?> _askPassword(bool wrongBefore) {
    if (!mounted) return Future.value();
    return showFincyDialog<String>(
      context,
      builder: (_) => _PasswordDialog(wrong: wrongBefore),
    );
  }

  String? get _accountOrNull => _account.isEmpty ? null : _account;

  /// Counts what the import would do for the bank and account on screen.
  Future<void> _refresh() async {
    final bank = _bank;
    final id = ++_asked;
    if (bank == null) {
      return setState(() {
        _preview = null;
        _previewFailed = false;
      });
    }
    final engine = ref.read(engineProvider);
    StatementPreview? preview;
    try {
      preview = await engine.previewStatement(
        _reading!,
        bank: engine.bankRowName(bank),
        accountLast4: _accountOrNull,
      );
    } on Object {
      preview = null;
    }
    if (!mounted || id != _asked) return;
    setState(() {
      _preview = preview;
      _previewFailed = preview == null;
    });
  }

  Future<void> _pickBank() async {
    final picked = await showFincyBottomSheet<(BankInfo, String)>(
      context,
      title: AppLocalizations.of(context).statementBankSheetTitle,
      builder: (_) => _BankSheet(
        banks: ref.read(engineProvider).supportedBanks,
        bank: _bank,
        account: _account,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _bank = picked.$1;
      _account = picked.$2;
    });
    unawaited(_refresh());
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _phase = _Phase.importing);
    final engine = ref.read(engineProvider);
    final int added;
    try {
      added = await engine.importStatement(
        _reading!,
        bank: engine.bankRowName(_bank!),
        accountLast4: _accountOrNull,
      );
    } on Object {
      showFincySnack(messenger, l10n.statementImportFailed);
      if (!mounted) return;
      return setState(() => _phase = _Phase.preview);
    }
    showFincySnack(messenger, l10n.statementAdded(added));
    if (!mounted) return;
    router.canPop() ? router.pop() : router.go(Routes.home);
  }

  void _again() => setState(() => _phase = _Phase.pick);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (_phase) {
      case _Phase.reading:
        return _frame(body: LoadingState(message: l10n.statementImportReading));
      case _Phase.importing:
        return _frame(body: LoadingState(message: l10n.statementImporting));
      case _Phase.scan:
        return _frame(
          body: ErrorState(
            title: l10n.statementImportScanTitle,
            message: l10n.statementImportScan,
            actionLabel: l10n.statementImportTryAgain,
            onAction: _again,
          ),
        );
      case _Phase.unreadable:
        return _frame(
          body: ErrorState(
            title: l10n.statementImportUnreadableTitle,
            message: l10n.statementImportUnreadable,
            actionLabel: l10n.statementImportTryAgain,
            onAction: _again,
          ),
        );
      case _Phase.pick:
        return _frame(
          body: _FileTarget(onTap: _choose),
          note: l10n.statementPrivacy,
          button: FincyButton(
            label: l10n.statementImportPick,
            onPressed: _choose,
          ),
        );
      case _Phase.preview:
        final preview = _preview;
        return _frame(
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: Space.screen),
            children: [
              _previewCard(l10n, preview),
              const SizedBox(height: Space.s16),
              if (_previewFailed)
                AuthError(l10n.statementPreviewFailed)
              else
                Reveal(child: preview == null ? null : _counts(l10n, preview)),
            ],
          ),
          button: preview == null
              ? null
              : FincyButton(
                  label: preview.toAdd == 0
                      ? l10n.statementSeePayments
                      : l10n.statementAdd(preview.toAdd),
                  onPressed: preview.toAdd == 0
                      ? () => context.pushReplacement(Routes.transactions)
                      : _import,
                ),
        );
    }
  }

  /// The title, [body], and what is pinned at the foot.
  Widget _frame({required Widget body, String? note, Widget? button}) =>
      FincyScaffold(
        body: Column(
          children: [
            FincyScreenHeader(
              title: AppLocalizations.of(context).statementImportTitle,
            ),
            Expanded(child: body),
            if (button != null)
              FincyBottomBar(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: Space.screen,
                    right: Space.screen,
                    top: Space.s8,
                    bottom: Space.s16 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (note != null) ...[
                        Text(
                          note,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall!
                              .copyWith(color: context.fincyColors.soft),
                        ),
                        const SizedBox(height: Space.s16),
                      ],
                      button,
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

  /// How much was missed, on silk, and which account it was checked against.
  Widget _previewCard(AppLocalizations l10n, StatementPreview? preview) {
    final reading = _reading!;
    final from = reading.from;
    final to = reading.to;
    final text = Theme.of(context).textTheme;
    final ink = Theme.of(context).brightness == Brightness.light
        ? Pigments.onDeep
        : Pigments.onBright;
    final line = ink.withValues(alpha: TxnTokens.onSilkLine);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: Silk(
        cover: true,
        child: Padding(
          padding: const EdgeInsets.all(Space.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (preview != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.statementMissed(preview.toAdd),
                    style: text.headlineSmall!.copyWith(color: ink),
                  ),
                ),
                const SizedBox(height: Space.s16),
                Divider(height: 1, color: line),
                const SizedBox(height: Space.s12),
              ],
              Text(
                _bank?.name ?? l10n.statementBankChoose,
                style: text.bodyLarge!.copyWith(color: ink),
              ),
              if (_accountOrNull != null)
                Text(
                  '••$_account',
                  style: text.bodyMedium!.copyWith(color: ink),
                ),
              if (from != null && to != null)
                Text(
                  l10n.statementPeriod(formatIstDate(from), formatIstDate(to)),
                  style: text.bodyMedium!.copyWith(color: ink),
                ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Semantics(
                  container: true,
                  button: true,
                  label: l10n.statementChange,
                  excludeSemantics: true,
                  onTap: _pickBank,
                  child: ControlTap(
                    key: const ValueKey('statement-change'),
                    onTap: _pickBank,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: Space.minTarget,
                        minHeight: Space.minTarget,
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          l10n.statementChange,
                          style: text.titleSmall!.copyWith(color: ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _counts(AppLocalizations l10n, StatementPreview preview) {
    final text = Theme.of(context).textTheme;
    final soft = context.fincyColors.soft;
    final line = [
      l10n.statementAlready(preview.alreadyInFincy),
      if (preview.unreadable > 0)
        l10n.statementUnreadableRows(preview.unreadable),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(line, style: text.bodyMedium!.copyWith(color: soft)),
        if (preview.toAdd == 0) ...[
          const SizedBox(height: Space.s8),
          Text(l10n.statementNothingNew, style: text.bodyMedium),
        ],
      ],
    );
  }
}

/// The outline of a file in the middle of the screen: a tap chooses one.
class _FileTarget extends StatelessWidget {
  const _FileTarget({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        child: MergeSemantics(
          child: Semantics(
            button: true,
            child: ControlTap(
              key: const ValueKey('statement-file'),
              onTap: onTap,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: TxnTokens.fileWidth,
                    height: TxnTokens.fileHeight,
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.text),
                      borderRadius: BorderRadius.circular(Radii.control),
                    ),
                    child: Icon(
                      Icons.upload_outlined,
                      size: Space.s48,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: Space.s24),
                  Text(
                    l10n.statementYourStatement,
                    textAlign: TextAlign.center,
                    style: text.headlineMedium,
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.statementTapToChoose,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium!.copyWith(color: colors.soft),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Which bank and account the statement is from. Pops both on "Use".
class _BankSheet extends StatefulWidget {
  const _BankSheet({
    required this.banks,
    required this.bank,
    required this.account,
  });

  final List<BankInfo> banks;
  final BankInfo? bank;
  final String account;

  @override
  State<_BankSheet> createState() => _BankSheetState();
}

class _BankSheetState extends State<_BankSheet> {
  late BankInfo? _bank = widget.bank;
  late final _account = TextEditingController(text: widget.account);

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  /// An empty field means any account; otherwise it needs all 4 digits.
  bool get _ready => _account.text.isEmpty || _account.text.length == 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final bank = _bank;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in widget.banks)
          Semantics(
            container: true,
            button: true,
            selected: b.id == bank?.id,
            inMutuallyExclusiveGroup: true,
            label: b.name,
            excludeSemantics: true,
            onTap: () => setState(() => _bank = b),
            child: ControlTap(
              onTap: () => setState(() => _bank = b),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s8),
                  child: Text(
                    b.name,
                    style: text.headlineSmall!.copyWith(
                      color: b.id == bank?.id ? colors.text : colors.soft,
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: Space.s16),
        TextField(
          key: const ValueKey('statement-account'),
          controller: _account,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 4,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: l10n.statementAccountHint,
            counterText: '',
          ),
        ),
        const SizedBox(height: Space.s16),
        FincyButton(
          key: const ValueKey('statement-use-bank'),
          label: bank == null
              ? l10n.statementBankChoose
              : l10n.statementUseBank(bank.name),
          onPressed: bank == null || !_ready
              ? null
              : () => Navigator.pop(context, (bank, _account.text)),
        ),
      ],
    );
  }
}

/// Asks for the PDF's password. The text lives in this dialog's state only:
/// it leaves as the dialog's result and is cleared on dispose.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.wrong});

  /// An earlier try did not open the file.
  final bool wrong;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      reverse: true,
      child: SilkDialog(
        title: l10n.statementPasswordTitle,
        message: l10n.statementPasswordBody,
        confirmLabel: l10n.statementPasswordOpen,
        onConfirm: () => Navigator.pop(context, _password.text),
        secondaryLabel: l10n.cancel,
        onSecondary: () => Navigator.pop(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.statementPasswordHint,
              ),
            ),
            if (widget.wrong) ...[
              const SizedBox(height: Space.s8),
              AuthError(l10n.statementPasswordWrong),
            ],
          ],
        ),
      ),
    );
  }
}
