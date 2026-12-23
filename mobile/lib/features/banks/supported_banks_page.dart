import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show BankInfo, BankKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../auth/auth_widgets.dart';
import '../onboarding/onboarding_flow.dart';
import 'bank_request.dart';

/// Ids of the banks that have messages in the inbox.
final seenBankIdsProvider = FutureProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(engineProvider).seenBankIds(),
);

/// How many sender codes sent money messages the app cannot read.
final unreadSenderCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(engineProvider).unreadSenderCount(),
);

/// The sheet that asks for a bank Fincy cannot read. A sheet, not a route, so
/// it also opens inside the sign-up flow.
Future<void> showBankRequest(BuildContext context) =>
    showFincyBottomSheet<void>(
      context,
      title: AppLocalizations.of(context).banksRequest,
      builder: (_) => const _RequestSheet(),
    );

/// Every bank Fincy can read, grouped by kind, with search and a way to ask
/// for a missing one. With [step] it is the first-run step after the SMS
/// disclosure; without, the Profile screen.
///
/// The list is bundled with the app, so it has no loading or error state of
/// its own; what the phone shows (banks found, unread senders) fills in when
/// the inbox read answers, and stays out when it fails. Nothing here needs
/// the SMS permission.
class SupportedBanksPage extends ConsumerStatefulWidget {
  const SupportedBanksPage({super.key, this.step});

  final OnboardingStep? step;

  @override
  ConsumerState<SupportedBanksPage> createState() => _SupportedBanksPageState();
}

class _SupportedBanksPageState extends ConsumerState<SupportedBanksPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _request() => unawaited(showBankRequest(context));

  List<Widget> _children(AppLocalizations l10n) {
    final query = _search.text.trim().toLowerCase();
    // Until the inbox read answers (or when it fails) nothing is ticked and no
    // unread card shows: the list does not guess what is on the phone.
    final seen = ref.watch(seenBankIdsProvider).value;
    final unread = ref.watch(unreadSenderCountProvider).value;
    final shown = [
      for (final b in ref.watch(engineProvider).supportedBanks)
        if (b.name.toLowerCase().contains(query)) b,
    ];
    final found = [
      for (final b in shown)
        if (seen != null && seen.contains(b.id)) b,
    ];
    final rest = [
      for (final b in shown)
        if (seen == null || !seen.contains(b.id)) b,
    ];
    return [
      AuthField(
        controller: _search,
        hint: l10n.banksSearchHint,
        label: l10n.banksSearchHint,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Space.s16),
      if (unread != null && unread > 0) ...[
        _UnreadCard(count: unread, onRequest: _request),
        const SizedBox(height: Space.s16),
      ],
      if (shown.isEmpty)
        EmptyState(
          icon: Icons.search_off,
          title: l10n.banksNoMatchTitle,
          message: l10n.banksNoMatchBody,
        ),
      if (found.isNotEmpty)
        _Section(title: l10n.banksFoundOnPhone, banks: found, ticked: true),
      for (final kind in BankKind.values)
        if (rest.any((b) => b.kind == kind))
          _Section(
            title: _kindTitle(l10n, kind),
            banks: [
              for (final b in rest)
                if (b.kind == kind) b,
            ],
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final step = widget.step;
    final children = _children(l10n);
    if (step != null) {
      return FirstRunScaffold(
        hero: FirstRunHero(
          title: l10n.banksSupportedTitle,
          subtitle: l10n.banksSupportedBody,
        ),
        body: children,
        actions: [
          FincyButton(
            label: l10n.banksContinue,
            onPressed: () =>
                unawaited(ref.read(onboardingFlowProvider).advance(step)),
          ),
          FincyButton(
            label: l10n.banksRequest,
            kind: FincyButtonKind.secondary,
            onPressed: _request,
          ),
        ],
      );
    }
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.banksSupportedRow),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                Space.screen,
                Space.s8,
                Space.screen,
                FincyContentInset.of(context) + Space.s24,
              ),
              children: [
                ...children,
                const SizedBox(height: Space.s8),
                FincyButton(
                  label: l10n.banksRequest,
                  kind: FincyButtonKind.secondary,
                  onPressed: _request,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _kindTitle(AppLocalizations l10n, BankKind kind) => switch (kind) {
  BankKind.bank => l10n.banksKindBank,
  BankKind.smallFinanceBank => l10n.banksKindSmallFinance,
  BankKind.paymentsBank => l10n.banksKindPayments,
  BankKind.wallet => l10n.banksKindWallet,
  BankKind.card => l10n.banksKindCard,
};

class _UnreadCard extends StatelessWidget {
  const _UnreadCard({required this.count, required this.onRequest});

  final int count;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.banksUnread(count),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: Space.s12),
          FincyButton(
            label: l10n.banksRequestUnread,
            kind: FincyButtonKind.secondary,
            onPressed: onRequest,
          ),
        ],
      ),
    );
  }
}

/// One group of banks: a heading and a box of rows. A [ticked] row says the
/// bank's messages are on this phone.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.banks,
    this.ticked = false,
  });

  final String title;
  final List<BankInfo> banks;
  final bool ticked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title),
          const SizedBox(height: Space.s8),
          FincyCard(
            padding: const EdgeInsets.symmetric(horizontal: LitTokens.padX),
            child: Column(
              children: [
                for (final (i, b) in banks.indexed) ...[
                  if (i > 0) Divider(height: 1, color: colors.line),
                  ListRow(
                    icon: _icon(b.kind),
                    title: b.name,
                    semanticsLabel: ticked ? l10n.banksFoundTick(b.name) : null,
                    trailing: ticked
                        ? Icon(Icons.check_circle, color: colors.accent)
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _icon(BankKind kind) => switch (kind) {
  BankKind.wallet => Icons.account_balance_wallet_outlined,
  BankKind.card => Icons.credit_card_outlined,
  _ => Icons.account_balance_outlined,
};

enum _Sending { idle, busy, sent, failed }

/// The sheet where the user types the bank to add. Nothing is kept when the
/// request fails.
class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  final _name = TextEditingController();
  var _status = _Sending.idle;
  var _sentName = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final name = _name.text.trim();
    setState(() => _status = _Sending.busy);
    var sent = true;
    try {
      await ref.read(bankRequestProvider).send(name);
    } on Object {
      sent = false;
    }
    if (!mounted) return;
    setState(() {
      _status = sent ? _Sending.sent : _Sending.failed;
      _sentName = name;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_status == _Sending.sent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.banksRequestSent(_sentName),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: Space.s24),
          FincyButton(
            label: l10n.banksRequestDone,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }
    final length = _name.text.trim().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthField(
          controller: _name,
          hint: l10n.banksRequestField,
          label: l10n.banksRequestField,
          maxLength: bankNameMaxLength,
          onChanged: (_) => setState(() {
            if (_status == _Sending.failed) _status = _Sending.idle;
          }),
        ),
        if (_status == _Sending.failed) AuthError(l10n.banksRequestFailed),
        const SizedBox(height: Space.s16),
        FincyButton(
          label: l10n.banksRequestSend,
          busy: _status == _Sending.busy,
          onPressed: length >= bankNameMinLength && _status != _Sending.busy
              ? () => unawaited(_send())
              : null,
        ),
      ],
    );
  }
}
