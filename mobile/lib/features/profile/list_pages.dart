import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/rings.dart';
import '../../widgets/satellite.dart';
import '../../widgets/states.dart';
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

/// The user's own UPI IDs. Fincy cannot tell them from payees yet, so the
/// list card says so instead of listing anything; the layout is the
/// prototype's (hero, list card, self-transfer note).
class UpiPage extends StatelessWidget {
  const UpiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return ProfileFrame(
      title: l10n.upiTitle,
      children: [
        PageHero(
          center: Icon(
            Icons.phone_android_outlined,
            size: ProfileTokens.heroIcon,
            color: colors.text,
          ),
        ),
        FincyCard(
          padding: FincyCard.inset,
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.upiEmptyTitle,
                  textAlign: TextAlign.center,
                  style: text.titleLarge,
                ),
              ),
              const SizedBox(height: Space.s8),
              Text(
                l10n.upiEmptyMessage,
                textAlign: TextAlign.center,
                style: text.bodyMedium!.copyWith(color: colors.text2),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.shield_outlined,
                size: Sizes.tileIcon,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(
                l10n.upiSelfNote,
                style: text.bodySmall!.copyWith(color: colors.text2),
              ),
            ),
          ],
        ),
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
          const SizedBox(height: Space.s12),
          _LanguagePreview(
            language: appLanguages.firstWhere(
              (l) => l.code == user.language,
              orElse: () => appLanguages.first,
            ),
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
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: FincyCard(
        padding: FincyCard.inset,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.languagePreview.toUpperCase(),
              style: text.labelSmall!.copyWith(color: colors.text3),
            ),
            const SizedBox(height: Space.s8),
            Text(language.tagline, style: text.titleLarge),
            const SizedBox(height: Space.s8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${language.food} ${formatRupees(const Paise(48600), sign: AmountSign.spend)} · ${language.salary} ',
                  ),
                  TextSpan(
                    text: formatRupees(
                      const Paise(8500000),
                      sign: AmountSign.income,
                    ),
                    style: TextStyle(
                      color: colors.income,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          ],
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
    final text = Theme.of(context).textTheme;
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
          PageHero(
            size: ProfileTokens.inviteRings,
            satellites: [
              RingSatellite(
                angle: ProfileTokens.inviteAngle,
                child: Satellite(
                  leading: Icon(
                    Icons.star_outline,
                    size: Sizes.pillIcon,
                    color: colors.text,
                  ),
                  label: l10n.inviteOneMonth,
                ),
              ),
            ],
          ),
          Text(
            l10n.inviteBody,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s16),
          FincyCard(
            padding: FincyCard.inset,
            child: Row(
              children: [
                Expanded(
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
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            referral.code,
                            style: text.headlineMedium,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s12),
                FincyButton(
                  label: l10n.inviteCopy,
                  kind: FincyButtonKind.secondary,
                  icon: Icons.copy_outlined,
                  expand: false,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final copied = l10n.inviteCopied;
                    await Clipboard.setData(ClipboardData(text: referral.code));
                    showFincySnack(messenger, copied);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s12),
          FincyCard(
            padding: FincyCard.inset,
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.group_outlined,
                    size: Sizes.heroTileIcon,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A teal bullet, centred on the title's first line.
                    Padding(
                      padding: const EdgeInsets.only(
                        top: Space.s8,
                        right: Space.s12,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: Space.s8),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t, style: text.titleMedium),
                          Text(
                            b,
                            style: text.bodyMedium!.copyWith(
                              color: colors.text2,
                            ),
                          ),
                        ],
                      ),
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
