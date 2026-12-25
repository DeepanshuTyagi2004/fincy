import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show BankInfo, BankKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_exception.dart';
import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/bank_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/app_tile.dart';
import '../../widgets/fincy_check.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/search_field.dart';
import '../../widgets/section_header.dart';
import '../../widgets/states.dart';
import '../auth/auth_widgets.dart';
import '../onboarding/onboarding_flow.dart';
import '../onboarding/step_top.dart';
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
      FincySearchField(
        controller: _search,
        hint: l10n.banksSearchHint,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Space.s16),
      Reveal(
        child: unread != null && unread > 0
            ? Padding(
                padding: const EdgeInsets.only(bottom: Space.s16),
                child: _UnreadCard(count: unread, onRequest: _request),
              )
            : null,
      ),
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
        top: StepTop(step),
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
                  kind: FincyButtonKind.outline,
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
    final colors = context.fincyColors;
    return Container(
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.banksUnread(count),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          FincyButton(
            label: l10n.banksRequestUnread,
            kind: FincyButtonKind.text,
            expand: false,
            onPressed: onRequest,
          ),
        ],
      ),
    );
  }
}

/// One group of banks: a heading with its count and open rows. A [ticked] row
/// says the bank's messages are on this phone.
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
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, total: ticked ? null : '${banks.length}'),
          const SizedBox(height: Space.s8),
          for (final b in banks)
            ListRow(
              leading: FincyAppTile.initial(b.name),
              title: b.name,
              titleMaxLines: null,
              semanticsLabel: ticked ? l10n.banksFoundTick(b.name) : null,
              trailing: ticked
                  ? Icon(Icons.check_circle, color: context.fincyColors.text)
                  : null,
            ),
        ],
      ),
    );
  }
}

enum _Sending { idle, busy, sent, failed, limit }

/// The sheet where the user types the bank to add. Nothing is kept when the
/// request fails.
class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  final _name = TextEditingController();
  final _message = TextEditingController();
  var _status = _Sending.idle;
  var _sentName = '';
  var _include = false;

  @override
  void dispose() {
    _name.dispose();
    _message.dispose();
    super.dispose();
  }

  /// The masked text of what is pasted, or null when there is nothing that may
  /// be sent. Always null in a build without samples.
  String? get _masked => ref.read(bankSampleProvider)
      ? ref.read(engineProvider).maskSample(_message.text)
      : null;

  void _edited() => setState(() {
    if (_status == _Sending.failed || _status == _Sending.limit) {
      _status = _Sending.idle;
    }
  });

  /// A new message must be read and ticked again.
  void _newMessage() {
    _include = false;
    _edited();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _message.text = text;
    _newMessage();
  }

  Future<void> _send() async {
    final name = _name.text.trim();
    final sample = _include ? _masked : null;
    setState(() => _status = _Sending.busy);
    var outcome = _Sending.sent;
    try {
      await ref.read(bankRequestProvider).send(name, sample: sample);
    } on ApiException catch (e) {
      outcome = e.status == 429 ? _Sending.limit : _Sending.failed;
    } on Object {
      outcome = _Sending.failed;
    }
    if (!mounted) return;
    setState(() {
      _status = outcome;
      _sentName = name;
    });
  }

  List<Widget> _sample(AppLocalizations l10n) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final soft = text.bodySmall!.copyWith(color: colors.soft);
    final masked = _masked;
    return [
      Text(
        l10n.bankSampleIntro,
        style: text.bodyMedium!.copyWith(color: colors.soft),
      ),
      const SizedBox(height: Space.s16),
      TextField(
        key: const ValueKey('bank-sample-field'),
        controller: _message,
        minLines: 2,
        maxLines: BankRequestTokens.messageLines,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        onChanged: (_) => _newMessage(),
        decoration: InputDecoration(labelText: l10n.bankSampleField),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FincyButton(
          key: const ValueKey('bank-sample-paste'),
          label: l10n.bankSamplePaste,
          icon: Icons.content_paste,
          kind: FincyButtonKind.text,
          expand: false,
          onPressed: () => unawaited(_paste()),
        ),
      ),
      const SizedBox(height: Space.s8),
      SectionHeader(title: l10n.bankSamplePreview),
      const SizedBox(height: Space.s8),
      Semantics(
        liveRegion: true,
        child: Text(
          masked ??
              (_message.text.trim().isEmpty
                  ? l10n.bankSampleEmpty
                  : l10n.bankSampleRefused),
          key: const ValueKey('bank-sample-preview'),
          style: masked == null ? soft : text.bodyMedium,
        ),
      ),
      if (masked != null) ...[
        const SizedBox(height: Space.s8),
        ListRow(
          title: l10n.bankSampleInclude,
          titleMaxLines: null,
          trailing: FincyCheck(
            key: const ValueKey('bank-sample-include'),
            value: _include,
            onChanged: (v) => setState(() => _include = v),
            label: l10n.bankSampleInclude,
          ),
          onTap: () => setState(() => _include = !_include),
        ),
      ],
      Text(l10n.bankSampleNote, style: soft),
      const SizedBox(height: Space.s16),
    ];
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
        if (ref.watch(bankSampleProvider)) ..._sample(l10n),
        AuthField(
          controller: _name,
          hint: l10n.banksRequestField,
          label: l10n.banksRequestField,
          maxLength: bankNameMaxLength,
          onChanged: (_) => _edited(),
        ),
        if (_status == _Sending.failed) AuthError(l10n.banksRequestFailed),
        if (_status == _Sending.limit) AuthError(l10n.banksRequestLimit),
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
