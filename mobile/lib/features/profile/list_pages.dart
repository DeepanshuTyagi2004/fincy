import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/list_row.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/states.dart';
import 'ledger_insights.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// Bank accounts Fincy has seen in the ledger.
class BanksPage extends ConsumerWidget {
  const BanksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final banks = bankAccounts(ref.watch(ledgerProvider).value ?? const []);
    if (banks.isEmpty) {
      return ProfileFrame.state(
        title: l10n.banksTitle,
        state: EmptyState(
          icon: Icons.account_balance_outlined,
          title: l10n.banksEmptyTitle,
          message: l10n.banksEmptyMessage,
        ),
      );
    }
    return ProfileFrame(
      title: l10n.banksTitle,
      children: [
        PageHero(
          center: Icon(
            Icons.account_balance_outlined,
            size: ProfileTokens.heroIcon,
            color: context.fincyColors.text,
          ),
          satellites: [
            for (final (i, b) in banks.take(2).indexed)
              RingSatellite(
                angle: i == 0
                    ? ProfileTokens.outerAngle
                    : ProfileTokens.innerAngle,
                child: Satellite(label: b.bank),
              ),
          ],
        ),
        RowGroup(
          rows: [
            for (final b in banks)
              ListRow(
                icon: Icons.account_balance_outlined,
                title: b.last4 == null
                    ? b.bank
                    : l10n.txnBankAccount(b.bank, b.last4!),
                subtitle: l10n.banksPayments(b.payments),
              ),
          ],
        ),
      ],
    );
  }
}

/// The user's own UPI IDs. Fincy cannot tell them from payees yet, so this
/// says so instead of listing anything.
class UpiPage extends StatelessWidget {
  const UpiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ProfileFrame(
      title: l10n.upiTitle,
      children: [
        const PageHero(),
        Semantics(
          header: true,
          child: Text(
            l10n.upiEmptyTitle,
            textAlign: TextAlign.center,
            style: text.headlineMedium,
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.upiEmptyMessage,
          textAlign: TextAlign.center,
          style: text.bodyMedium!.copyWith(color: context.fincyColors.text2),
        ),
      ],
    );
  }
}

/// The languages the profile can be set to. The interface is English for now.
const appLanguages = [
  (code: 'en', native: 'English', english: 'English'),
  (code: 'hi', native: 'हिन्दी', english: 'Hindi'),
  (code: 'ta', native: 'தமிழ்', english: 'Tamil'),
  (code: 'te', native: 'తెలుగు', english: 'Telugu'),
  (code: 'bn', native: 'বাংলা', english: 'Bengali'),
  (code: 'mr', native: 'मराठी', english: 'Marathi'),
  (code: 'kn', native: 'ಕನ್ನಡ', english: 'Kannada'),
];

class LanguagePage extends ConsumerWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return asyncFrame(
      context,
      ref,
      title: l10n.languageTitle,
      provider: profileProvider,
      builder: (user) => ProfileFrame(
        title: l10n.languageTitle,
        children: [
          const PageHero(),
          RowGroup(
            rows: [
              for (final lang in appLanguages)
                ListRow(
                  title: lang.native,
                  subtitle: lang.english,
                  trailing: lang.code == user.language
                      ? Icon(Icons.check, color: colors.accent)
                      : null,
                  semanticsLabel: lang.code == user.language
                      ? l10n.languageSelected(lang.english)
                      : lang.english,
                  onTap: () => runGuarded(
                    context,
                    () => ref.read(profileProvider.notifier).save({
                      'language': lang.code,
                    }),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Text(
            l10n.languageNote,
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(color: colors.text3),
          ),
        ],
      ),
    );
  }
}

/// The user's referral code and what it has earned.
class InvitePage extends ConsumerWidget {
  const InvitePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return asyncFrame(
      context,
      ref,
      title: l10n.inviteTitle,
      provider: referralProvider,
      builder: (referral) => ProfileFrame(
        title: l10n.inviteTitle,
        children: [
          const PageHero(),
          Text(
            l10n.inviteBody,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s24),
          GlassPanel(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.inviteYourCode,
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
                Semantics(
                  label: l10n.inviteCodeLabel(referral.code),
                  excludeSemantics: true,
                  child: Text(referral.code, style: text.headlineMedium),
                ),
                const SizedBox(height: Space.s12),
                FincyButton(
                  label: l10n.inviteCopy,
                  kind: FincyButtonKind.secondary,
                  icon: Icons.copy_outlined,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final copied = l10n.inviteCopied;
                    await Clipboard.setData(ClipboardData(text: referral.code));
                    messenger.showSnackBar(SnackBar(content: Text(copied)));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          GlassPanel(
            padding: const EdgeInsets.all(Space.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.inviteJoined(referral.joined),
                  style: text.titleMedium,
                ),
                Text(
                  l10n.inviteMonthsEarned(referral.freeMonthsEarned),
                  style: text.bodySmall!.copyWith(color: colors.text3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What is new and the common questions.
class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final faqs = [
      (l10n.helpFaq1Q, l10n.helpFaq1A),
      (l10n.helpFaq2Q, l10n.helpFaq2A),
      (l10n.helpFaq3Q, l10n.helpFaq3A),
      (l10n.helpFaq4Q, l10n.helpFaq4A),
    ];
    return ProfileFrame(
      title: l10n.helpTitle,
      children: [
        const PageHero(),
        RowGroup(
          title: l10n.helpWhatsNew,
          rows: [
            for (final (t, b) in [
              (l10n.helpNew1Title, l10n.helpNew1Body),
              (l10n.helpNew2Title, l10n.helpNew2Body),
              (l10n.helpNew3Title, l10n.helpNew3Body),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t, style: text.titleMedium),
                    Text(
                      b,
                      style: text.bodyMedium!.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
          ],
        ),
        RowGroup(
          title: l10n.helpQuestions,
          rows: [
            for (final (i, faq) in faqs.indexed)
              Semantics(
                expanded: _open == i,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () =>
                          setState(() => _open = _open == i ? null : i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: Space.minTarget,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(faq.$1, style: text.titleMedium),
                            ),
                            Icon(
                              _open == i
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              color: colors.text3,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_open == i)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.s12),
                        child: Text(
                          faq.$2,
                          style: text.bodyMedium!.copyWith(color: colors.text2),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
