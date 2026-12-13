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
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import '../../widgets/states.dart';
import '../auth/auth_widgets.dart';
import '../profile/profile_frame.dart';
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
  final _account = TextEditingController();
  _Phase _phase = _Phase.pick;
  StatementReading? _reading;
  BankInfo? _bank;
  StatementPreview? _preview;

  /// The last preview could not be worked out.
  bool _previewFailed = false;

  /// Counts the previews asked for, so a slow one never shows over a newer.
  int _asked = 0;

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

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
    _account.text = reading.accountLast4 ?? '';
    _preview = null;
    _previewFailed = false;
    setState(() => _phase = _Phase.preview);
    unawaited(_refresh());
  }

  Future<String?> _askPassword(bool wrongBefore) {
    if (!mounted) return Future.value();
    return showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(wrong: wrongBefore),
    );
  }

  /// An empty field means any account; otherwise it needs all 4 digits.
  bool get _accountReady => _account.text.isEmpty || _account.text.length == 4;

  String? get _accountOrNull => _account.text.isEmpty ? null : _account.text;

  /// Counts what the import would do for the bank and account on screen.
  Future<void> _refresh() async {
    final bank = _bank;
    final id = ++_asked;
    if (bank == null || !_accountReady) {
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
    final banks = ref.read(engineProvider).supportedBanks;
    final picked = await showFincyBottomSheet<BankInfo>(
      context,
      title: AppLocalizations.of(context).statementBankSheetTitle,
      builder: (sheet) => RowGroup(
        rows: [
          for (final b in banks)
            ListRow(
              icon: Icons.account_balance_outlined,
              title: b.name,
              onTap: () => Navigator.pop(sheet, b),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _bank = picked);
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
    final title = l10n.statementImportTitle;
    switch (_phase) {
      case _Phase.reading:
        return ProfileFrame.state(
          title: title,
          state: LoadingState(message: l10n.statementImportReading),
        );
      case _Phase.importing:
        return ProfileFrame.state(
          title: title,
          state: LoadingState(message: l10n.statementImporting),
        );
      case _Phase.scan:
        return ProfileFrame.state(
          title: title,
          state: ErrorState(
            title: l10n.statementImportScanTitle,
            message: l10n.statementImportScan,
            actionLabel: l10n.statementImportTryAgain,
            onAction: _again,
          ),
        );
      case _Phase.unreadable:
        return ProfileFrame.state(
          title: title,
          state: ErrorState(
            title: l10n.statementImportUnreadableTitle,
            message: l10n.statementImportUnreadable,
            actionLabel: l10n.statementImportTryAgain,
            onAction: _again,
          ),
        );
      case _Phase.pick:
        return ProfileFrame(
          title: title,
          bottom: FincyButton(
            label: l10n.statementImportPick,
            icon: Icons.picture_as_pdf_outlined,
            onPressed: _choose,
          ),
          children: [
            Text(
              l10n.statementImportIntro,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.fincyColors.text2,
              ),
            ),
          ],
        );
      case _Phase.preview:
        final preview = _preview;
        return ProfileFrame(
          title: title,
          bottom: preview == null || preview.toAdd == 0
              ? null
              : FincyButton(
                  label: l10n.statementAdd(preview.toAdd),
                  onPressed: _import,
                ),
          children: [
            _bankRow(l10n),
            const SizedBox(height: Space.s12),
            AuthField(
              controller: _account,
              hint: l10n.statementAccountHint,
              label: l10n.statementAccountLabel,
              prefix: '••',
              keyboardType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 4,
              onChanged: (_) => unawaited(_refresh()),
            ),
            const SizedBox(height: Space.s16),
            if (_previewFailed)
              AuthError(l10n.statementPreviewFailed)
            else
              Reveal(child: preview == null ? null : _counts(l10n, preview)),
          ],
        );
    }
  }

  Widget _bankRow(AppLocalizations l10n) {
    final reading = _reading!;
    final from = reading.from;
    final to = reading.to;
    return RowGroup(
      rows: [
        ListRow(
          icon: Icons.account_balance_outlined,
          title: _bank?.name ?? l10n.statementBankChoose,
          subtitle: from == null || to == null
              ? null
              : l10n.statementPeriod(formatIstDate(from), formatIstDate(to)),
          trailing: const Icon(Icons.expand_more),
          onTap: _pickBank,
        ),
      ],
    );
  }

  Widget _counts(AppLocalizations l10n, StatementPreview preview) {
    final text = Theme.of(context).textTheme;
    final line = [
      l10n.statementCounts(preview.alreadyInFincy, preview.toAdd),
      if (preview.unreadable > 0)
        l10n.statementUnreadableRows(preview.unreadable),
    ].join(' · ');
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line, style: text.bodyMedium),
          if (preview.toAdd == 0) ...[
            const SizedBox(height: Space.s8),
            Text(
              l10n.statementNothingNew,
              style: text.bodySmall!.copyWith(color: context.fincyColors.text2),
            ),
          ],
        ],
      ),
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
    final text = Theme.of(context).textTheme;
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.statementPasswordTitle, style: text.titleLarge),
            const SizedBox(height: Space.s8),
            Text(
              l10n.statementPasswordBody,
              style: text.bodyMedium!.copyWith(
                color: context.fincyColors.text2,
              ),
            ),
            const SizedBox(height: Space.s16),
            AuthField(
              controller: _password,
              hint: l10n.statementPasswordHint,
              label: l10n.statementPasswordHint,
              obscureText: true,
            ),
            if (widget.wrong) ...[
              const SizedBox(height: Space.s8),
              AuthError(l10n.statementPasswordWrong),
            ],
            const SizedBox(height: Space.s24),
            ButtonPair(
              secondary: FincyButton(
                label: l10n.cancel,
                kind: FincyButtonKind.secondary,
                onPressed: () => Navigator.pop(context),
              ),
              primary: FincyButton(
                label: l10n.statementPasswordOpen,
                onPressed: () => Navigator.pop(context, _password.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
