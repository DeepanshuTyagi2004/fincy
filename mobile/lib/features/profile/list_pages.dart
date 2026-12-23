import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/states.dart';
import '../insights/silk_panel.dart';
import '../shell/fincy_snack.dart';
import '../splits/share_text.dart' show inviteSharerProvider;
import 'ledger_insights.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// Bank accounts Fincy has seen in the ledger.
class BanksPage extends ConsumerWidget {
  const BanksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return asyncFrame(
      context,
      ref,
      title: l10n.banksTitle,
      provider: ledgerProvider,
      builder: (entries) => _banks(context, bankAccounts(entries)),
    );
  }

  Widget _banks(BuildContext context, List<BankAccount> banks) {
    final l10n = AppLocalizations.of(context);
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
        RowGroup(
          rows: [
            navRow(
              context,
              icon: Icons.fact_check_outlined,
              title: l10n.banksBalanceChecks,
              subtitle: l10n.banksBalanceChecksSub,
              route: Routes.balanceChecks,
            ),
            navRow(
              context,
              icon: Icons.verified_outlined,
              title: l10n.banksSupportedRow,
              subtitle: l10n.banksSupportedRowSub,
              route: Routes.supportedBanks,
            ),
          ],
        ),
        const SizedBox(height: Space.s24),
        FincyButton(
          label: l10n.banksAddStatement,
          icon: Icons.upload_file_outlined,
          kind: FincyButtonKind.outline,
          onPressed: () => context.push(Routes.statementImport),
        ),
      ],
    );
  }
}

/// The user's own UPI IDs. Fincy cannot tell them from payees yet, so the
/// list card says so instead of listing anything; the layout is the
/// prototype's (hero, list card, self-transfer note).
class UpiPage extends StatelessWidget {
  const UpiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return ProfileFrame(
      title: l10n.upiTitle,
      children: [
        InsightsSilkPanel(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: Space.s48),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.upiEmptyTitle,
                      style: FincyType.say34.copyWith(color: ink),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.upiEmptyMessage,
                    style: FincyType.p.copyWith(color: context.fincyColors.soft),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: Space.s16),
        Text(l10n.upiSelfNote, style: FincyType.p.copyWith(color: colors.soft)),
      ],
    );
  }
}

/// The languages the profile can be set to. The interface is English for now.
/// [tagline], [food] and [salary] are the sample shown on the preview card,
/// written in the language itself.
const appLanguages = [
  (
    code: 'en',
    native: 'English',
    english: 'English',
    tagline: 'Know where your money goes.',
    food: 'Food',
    salary: 'Salary',
  ),
  (
    code: 'hi',
    native: 'हिन्दी',
    english: 'Hindi',
    tagline: 'जानिए आपका पैसा कहाँ जाता है।',
    food: 'खाना',
    salary: 'वेतन',
  ),
  (
    code: 'ta',
    native: 'தமிழ்',
    english: 'Tamil',
    tagline: 'உங்கள் பணம் எங்கே செல்கிறது என்று அறியுங்கள்.',
    food: 'உணவு',
    salary: 'சம்பளம்',
  ),
  (
    code: 'te',
    native: 'తెలుగు',
    english: 'Telugu',
    tagline: 'మీ డబ్బు ఎక్కడికి వెళ్తుందో తెలుసుకోండి.',
    food: 'ఆహారం',
    salary: 'జీతం',
  ),
  (
    code: 'bn',
    native: 'বাংলা',
    english: 'Bengali',
    tagline: 'আপনার টাকা কোথায় যায় জানুন।',
    food: 'খাবার',
    salary: 'বেতন',
  ),
  (
    code: 'mr',
    native: 'मराठी',
    english: 'Marathi',
    tagline: 'तुमचा पैसा कुठे जातो ते जाणून घ्या.',
    food: 'जेवण',
    salary: 'पगार',
  ),
  (
    code: 'kn',
    native: 'ಕನ್ನಡ',
    english: 'Kannada',
    tagline: 'ನಿಮ್ಮ ಹಣ ಎಲ್ಲಿಗೆ ಹೋಗುತ್ತದೆ ಎಂದು ತಿಳಿಯಿರಿ.',
    food: 'ಆಹಾರ',
    salary: 'ಸಂಬಳ',
  ),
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
          _LanguagePreview(
            language: appLanguages.firstWhere(
              (l) => l.code == user.language,
              orElse: () => appLanguages.first,
            ),
          ),
          RowGroup(
            rows: [
              for (final lang in appLanguages)
                ListRow(
                  title: lang.native,
                  subtitle: lang.english,
                  trailing: lang.code == user.language
                      ? Icon(Icons.check, color: colors.text)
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
            ).textTheme.bodySmall!.copyWith(color: colors.soft),
          ),
        ],
      ),
    );
  }
}

/// The sample card under the language list: a tagline and a spend and income
/// line in the saved language, so the choice shows before it is in the app.
class _LanguagePreview extends StatelessWidget {
  const _LanguagePreview({required this.language});

  final ({
    String code,
    String native,
    String english,
    String tagline,
    String food,
    String salary,
  })
  language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      child: InsightsSilkPanel(
        pigment: Pigments.plain,
        child: Builder(
          builder: (context) {
            final colors = context.fincyColors;
            final money = formatRupees(
              const Paise(48600),
              sign: AmountSign.spend,
            );
            final pay = formatRupees(
              const Paise(8500000),
              sign: AmountSign.income,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.languagePreview,
                  style: FincyType.body.copyWith(color: colors.text),
                ),
                const SizedBox(height: Space.s24),
                Text(
                  language.tagline,
                  style: FincyType.say26.copyWith(color: colors.text),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  '${language.food} $money · ${language.salary} $pay',
                  style: FincyType.p.copyWith(color: colors.soft),
                ),
              ],
            );
          },
        ),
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
    return asyncFrame(
      context,
      ref,
      title: l10n.inviteTitle,
      provider: referralProvider,
      builder: (referral) => ProfileFrame(
        title: l10n.inviteTitle,
        bottom: FincyButton(
          key: const ValueKey('invite-share'),
          label: l10n.inviteShare,
          icon: Icons.ios_share,
          onPressed: () => ref.read(inviteSharerProvider)(
            l10n.inviteShareText(referral.code),
          ),
        ),
        children: [
          InsightsSilkPanel(
            pigment: Pigments.of('subscriptions'),
            child: Builder(
              builder: (context) {
                final ink = context.fincyColors.text;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.premiumBrand,
                      style: FincyType.body.copyWith(color: ink),
                    ),
                    const SizedBox(height: Space.s48),
                    Text(
                      l10n.inviteOneMonth,
                      style: FincyType.say48.copyWith(color: ink),
                    ),
                    const SizedBox(height: Space.s48),
                    Divider(height: 1, color: context.fincyColors.line),
                    const SizedBox(height: Space.s12),
                    Text(
                      l10n.inviteYourCode,
                      style: FincyType.s.copyWith(
                        color: context.fincyColors.soft,
                      ),
                    ),
                    Semantics(
                      label: l10n.inviteCodeLabel(referral.code),
                      excludeSemantics: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          referral.code,
                          style: FincyType.n32.copyWith(color: ink),
                        ),
                      ),
                    ),
                    FincyButton(
                      label: l10n.inviteCopy,
                      kind: FincyButtonKind.text,
                      icon: Icons.copy_outlined,
                      expand: false,
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final copied = l10n.inviteCopied;
                        await Clipboard.setData(
                          ClipboardData(text: referral.code),
                        );
                        showFincySnack(messenger, copied);
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Space.s16),
          Text(
            l10n.inviteBody,
            style: FincyType.p.copyWith(color: colors.soft),
          ),
          RowGroup(
            rows: [
              ListRow(
                icon: Icons.group_outlined,
                title: l10n.inviteJoined(referral.joined),
                subtitle: l10n.inviteMonthsEarned(referral.freeMonthsEarned),
                titleMaxLines: null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What is new and the common questions.
class HelpPage extends ConsumerStatefulWidget {
  const HelpPage({super.key});

  @override
  ConsumerState<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends ConsumerState<HelpPage> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final faqs = [
      ios
          ? (l10n.helpFaq1QIos, l10n.helpFaq1AIos)
          : (l10n.helpFaq1Q, l10n.helpFaq1A),
      (l10n.helpFaq2Q, l10n.helpFaq2A),
      (l10n.helpFaq3Q, l10n.helpFaq3A),
      (l10n.helpFaq4Q, l10n.helpFaq4A),
    ];
    return ProfileFrame(
      title: l10n.helpTitle,
      children: [
        InsightsSilkPanel(
          pigment: Pigments.plain,
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.s48),
                Text(
                  l10n.helpHero,
                  style: FincyType.say34.copyWith(
                    color: context.fincyColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
        RowGroup(
          title: l10n.helpWhatsNew,
          rows: [
            for (final (t, b) in [
              (l10n.helpNew1Title, l10n.helpNew1Body),
              (l10n.helpNew2Title, l10n.helpNew2Body),
              (l10n.helpNew3Title, l10n.helpNew3Body),
            ])
              ListRow(
                title: t,
                titleMaxLines: null,
                footer: Text(
                  b,
                  style: text.bodyMedium!.copyWith(color: colors.soft),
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
                              color: colors.soft,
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
                          style: text.bodyMedium!.copyWith(color: colors.soft),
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
