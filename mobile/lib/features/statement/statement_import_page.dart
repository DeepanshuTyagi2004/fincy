import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../banks/supported_banks_page.dart' show showBankRequest;
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/morph.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
import '../../widgets/search_field.dart';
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

  /// The missing rows the user unticked: they are not added.
  final Set<StatementRow> _leftOut = {};

  /// Narrows the rows shown; ticks and counts still cover them all.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The last preview could not be worked out.
  bool _previewFailed = false;

  /// Counts the previews asked for, so a slow one never shows over a newer.
  int _asked = 0;

  Future<void> _choose() async {
    final StatementReading? reading;
    try {
      final path = await ref.read(statementFilePickerProvider)();
      if (path == null || !mounted) return;
      setState(() => _phase = _Phase.reading);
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
    _search.clear();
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
      _leftOut.clear();
      _preview = preview;
      _previewFailed = preview == null;
    });
  }

  Future<void> _pickBank() async {
    // The sheet draws itself, to pin the digits and Use under the long list.
    final picked = await showFincyBottomSheet<(BankInfo, String)>(
      context,
      framed: false,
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
        leaveOut: {..._leftOut},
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
            secondaryLabel: l10n.statementImportAskBank,
            onSecondary: () => showBankRequest(context),
          ),
        );
      case _Phase.pick:
        // Large text has no room for the note above the button.
        final scrolls = stackButtons(context);
        return _frame(
          body: _FileTarget(
            onTap: _choose,
            note: scrolls ? l10n.statementPrivacy : null,
          ),
          note: scrolls ? null : l10n.statementPrivacy,
          button: FincyButton(
            label: l10n.statementImportPick,
            onPressed: _choose,
          ),
        );
      case _Phase.preview:
        final preview = _preview;
        final missing = preview?.missing ?? const <StatementRow>[];
        final ticked = missing.length - _leftOut.length;
        final query = _search.text.trim();
        final shown = query.isEmpty
            ? missing
            : [
                for (final r in missing)
                  if (matchesSearch(_rowText(l10n, r), query)) r,
              ];
        return _frame(
          // Built as it scrolls: a statement can miss hundreds of rows.
          body: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            itemCount: shown.length + 1,
            itemBuilder: (context, i) => i == 0
                ? _head(
                    l10n,
                    preview,
                    searchable:
                        missing.length >= ListSearch.defaultMinimum ||
                        query.isNotEmpty,
                    noneFor: shown.isEmpty && query.isNotEmpty ? query : null,
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                    child: _missingRow(l10n, shown[i - 1]),
                  ),
          ),
          button: preview == null
              ? null
              : FincyButton(
                  label: preview.toAdd == 0
                      ? l10n.statementSeePayments
                      : l10n.statementAdd(ticked),
                  onPressed: preview.toAdd == 0
                      ? () => context.pushReplacement(Routes.transactions)
                      : ticked == 0
                      ? null
                      : _import,
                ),
        );
    }
  }

  /// The silk card, then what is already there and the tick-all action.
  Widget _head(
    AppLocalizations l10n,
    StatementPreview? preview, {
    required bool searchable,
    required String? noneFor,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _previewCard(l10n, preview),
      const SizedBox(height: Space.s16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Reveal(
              child: _previewFailed
                  ? AuthError(l10n.statementPreviewFailed)
                  : null,
            ),
            Reveal(
              child: _previewFailed || preview == null
                  ? null
                  : _counts(l10n, preview),
            ),
          ],
        ),
      ),
      Reveal(
        child: searchable
            ? Padding(
                padding: const EdgeInsets.only(
                  left: Space.s8,
                  top: Space.s12,
                  right: Space.s8,
                ),
                child: FincySearchField(
                  fieldKey: const ValueKey('list-search'),
                  controller: _search,
                  hint: l10n.listSearchHint,
                  onChanged: (_) => setState(() {}),
                ),
              )
            : null,
      ),
      Reveal(
        child: noneFor == null
            ? null
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s24),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.listSearchNone(noneFor),
                    key: const ValueKey('list-search-none'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: context.fincyColors.soft,
                    ),
                  ),
                ),
              ),
      ),
    ],
  );

  /// What a row shows, to search by.
  String _rowText(AppLocalizations l10n, StatementRow row) => [
    row.payee?.value ?? l10n.statementNoName,
    formatIstDate(row.day),
    formatRupees(
      row.amount,
      sign: row.direction == Direction.credit
          ? AmountSign.income
          : AmountSign.spend,
    ),
  ].join(' ');

  Widget _missingRow(AppLocalizations l10n, StatementRow row) {
    final ticked = !_leftOut.contains(row);
    final received = row.direction == Direction.credit;
    final sign = received ? AmountSign.income : AmountSign.spend;
    final name = row.payee?.value ?? l10n.statementNoName;
    final date = formatIstDate(row.day);
    void toggle() =>
        setState(() => ticked ? _leftOut.add(row) : _leftOut.remove(row));
    return Semantics(
      container: true,
      checked: ticked,
      label: '$name, $date, ${formatRupees(row.amount, sign: sign)}',
      excludeSemantics: true,
      onTap: toggle,
      child: ListRow(
        leading: FincyCheck(
          value: ticked,
          onChanged: (_) => toggle(),
          label: name,
        ),
        title: name,
        subtitle: date,
        trailing: AmountText(row.amount, sign: sign),
        onTap: toggle,
      ),
    );
  }

  /// The title, [body], and what is pinned at the foot.
  Widget _frame({required Widget body, String? note, Widget? button}) =>
      FincyScaffold(
        body: Column(
          children: [
            FincyScreenHeader(
              title: AppLocalizations.of(context).statementImportTitle,
            ),
            // One phase fades into the next.
            Expanded(
              child: Morph(
                fill: true,
                child: KeyedSubtree(key: ValueKey(_phase), child: body),
              ),
            ),
            Reveal(
              child: button == null
                  ? null
                  : FincyBottomBar(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: Space.screen,
                          right: Space.screen,
                          top: Space.s8,
                          bottom:
                              Space.s16 + MediaQuery.paddingOf(context).bottom,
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
    const ink = Pigments.onBrass;
    var spent = 0;
    var received = 0;
    for (final r in preview?.missing ?? const <StatementRow>[]) {
      r.direction == Direction.credit
          ? received += r.amount.value
          : spent += r.amount.value;
    }
    return CoverCard(
      pigment: Pigments.plain,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Reveal(
            child: preview == null
                ? null
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.statementMissed(preview.toAdd),
                          style: text.titleMedium!.copyWith(color: ink),
                        ),
                      ),
                      if (preview.toAdd > 0) ...[
                        const SizedBox(height: Space.s16),
                        AmountText(
                          Paise(spent > 0 ? spent : received),
                          key: const ValueKey('statement-total'),
                          size: AmountSize.hero,
                          color: ink,
                          alignment: AlignmentDirectional.centerStart,
                        ),
                        Text(
                          spent > 0
                              ? l10n.statementSpentMissing
                              : l10n.statementReceivedMissing,
                          style: text.bodyMedium!.copyWith(color: ink),
                        ),
                        if (spent > 0 && received > 0)
                          Text(
                            l10n.statementAlsoReceived(
                              formatRupees(Paise(received)),
                            ),
                            style: text.bodyMedium!.copyWith(color: ink),
                          ),
                      ],
                      const SizedBox(height: Space.s16),
                      Divider(
                        height: 1,
                        color: ink.withValues(alpha: TxnTokens.onSilkLine),
                      ),
                      const SizedBox(height: Space.s12),
                    ],
                  ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                        l10n.statementPeriod(
                          formatIstDate(from),
                          formatIstDate(to),
                        ),
                        style: text.bodyMedium!.copyWith(color: ink),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s12),
              _TextAction(
                key: const ValueKey('statement-change'),
                label: l10n.statementChange,
                color: ink,
                onTap: _pickBank,
              ),
            ],
          ),
        ],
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
    final none = _leftOut.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(line, style: text.bodyMedium!.copyWith(color: soft)),
            ),
            if (preview.toAdd > 0) ...[
              const SizedBox(width: Space.s12),
              _TextAction(
                key: const ValueKey('statement-tick-all'),
                label: none ? l10n.statementUntickAll : l10n.statementTickAll,
                onTap: () => setState(
                  () => none
                      ? _leftOut.addAll(preview.missing)
                      : _leftOut.clear(),
                ),
              ),
            ],
          ],
        ),
        Reveal(
          child: preview.toAdd == 0
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s8),
                  child: Text(l10n.statementNothingNew, style: text.bodyMedium),
                )
              : null,
        ),
      ],
    );
  }
}

/// A word that acts, with a 48 px target.
class _TextAction extends StatelessWidget {
  const _TextAction({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
  });

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: ControlTap(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: Space.minTarget,
          minHeight: Space.minTarget,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.titleSmall!.copyWith(color: color),
          ),
        ),
      ),
    ),
  );
}

/// The outline of a file in the middle of the screen: a tap chooses one.
class _FileTarget extends StatelessWidget {
  const _FileTarget({required this.onTap, this.note});

  final VoidCallback onTap;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Space.screen),
        child: Column(
          children: [
            MergeSemantics(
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
                      PosterText(
                        l10n.statementYourStatement,
                        textAlign: TextAlign.center,
                        style: text.headlineMedium!,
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
            if (note case final note?) ...[
              const SizedBox(height: Space.s24),
              Text(
                note,
                textAlign: TextAlign.center,
                style: text.bodySmall!.copyWith(color: colors.soft),
              ),
            ],
          ],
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
    // The digits the statement or the user gave, against that bank only.
    String name(BankInfo b) => b.id == widget.bank?.id && widget.account != ''
        ? l10n.askGapAccount(b.name, widget.account)
        : b.name;
    return FincyBottomSheet(
      title: l10n.statementBankSheetTitle,
      pinned: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
      ),
      child: ListSearch<BankInfo>(
        items: widget.banks,
        text: (b) => b.name,
        builder: (context, shown) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final b in shown)
              Semantics(
                container: true,
                button: true,
                selected: b.id == bank?.id,
                inMutuallyExclusiveGroup: true,
                label: name(b),
                excludeSemantics: true,
                onTap: () => setState(() => _bank = b),
                child: ControlTap(
                  onTap: () => setState(() => _bank = b),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Space.minTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.s8),
                      child: Text(
                        name(b),
                        style: text.headlineSmall!.copyWith(
                          color: b.id == bank?.id ? colors.text : colors.soft,
                        ),
                      ),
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
