import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/format.dart';
import '../../app/import_controller.dart' show platformProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/silk_panel.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/list_row.dart';
import '../../widgets/list_search.dart';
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
          actionLabel: l10n.banksAddStatement,
          onAction: () => context.push(Routes.statementImport),
          secondaryLabel: l10n.banksSupportedRow,
          onSecondary: () => context.push(Routes.supportedBanks),
        ),
      );
    }
    String name(BankAccount b) =>
        b.last4 == null ? b.bank : l10n.txnBankAccount(b.bank, b.last4!);
    return ProfileFrame(
      title: l10n.banksTitle,
      children: [
        const SizedBox(height: Space.s24),
        ListSearch<BankAccount>(
          items: banks,
          text: (b) => '${name(b)} ${l10n.banksPayments(b.payments)}',
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, b) in shown.indexed) ...[
                if (i > 0) Divider(height: 1, color: context.fincyColors.line),
                ListRow(
                  icon: Icons.account_balance_outlined,
                  title: name(b),
                  subtitle: l10n.banksPayments(b.payments),
                ),
              ],
            ],
          ),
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

/// Not linked from anywhere until IDs can be added (#258).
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
        SilkPanel(
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: Space.s48),
                  Semantics(
                    header: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Text(
                        l10n.upiEmptyTitle,
                        style: FincyType.say34.copyWith(color: ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.upiEmptyMessage,
                    style: FincyType.p.copyWith(
                      color: context.fincyColors.soft,
                    ),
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
          EdgeCard(
            child: _LanguagePreview(
              language: appLanguages.firstWhere(
                (l) => l.code == user.language,
                orElse: () => appLanguages.first,
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          Wrap(
            spacing: Space.s8,
            children: [
              for (final lang in appLanguages)
                FincyChip(
                  label: lang.native,
                  single: true,
                  selected: lang.code == user.language,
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
      child: SilkPanel(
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
          SilkPanel(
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
                    const SizedBox(height: Space.s32),
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: FrameTokens.posterMaxScale,
                      child: Text(
                        l10n.inviteHead,
                        style: FincyType.say48.copyWith(color: ink),
                      ),
                    ),
                    const SizedBox(height: Space.s32),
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

/// One question of Help: what it asks, the answer, the colour it wears and,
/// where there is a screen to act on, the way there.
typedef _Faq = ({
  String question,
  String topic,
  String answer,
  String? action,
  String? route,
});

List<_Faq> _faqs(AppLocalizations l10n, {required bool ios}) => [
  (
    question: ios ? l10n.helpFaq1QIos : l10n.helpFaq1Q,
    topic: l10n.helpTopic1,
    answer: ios ? l10n.helpFaq1AIos : l10n.helpFaq1A,
    action: l10n.helpSeeBanks,
    route: Routes.supportedBanks,
  ),
  (
    question: l10n.helpFaq2Q,
    topic: l10n.helpTopic2,
    answer: l10n.helpFaq2A,
    action: l10n.helpSeePrivacy,
    route: Routes.settingsOf('privacy'),
  ),
  (
    question: l10n.helpFaq3Q,
    topic: l10n.helpTopic3,
    answer: l10n.helpFaq3A,
    action: null,
    route: null,
  ),
  (
    question: l10n.helpFaq4Q,
    topic: l10n.helpTopic4,
    answer: l10n.helpFaq4A,
    action: l10n.helpSeePlan,
    route: Routes.settingsOf('plan'),
  ),
  (
    question: l10n.helpFaq5Q,
    topic: l10n.helpTopic5,
    answer: l10n.helpFaq5A,
    action: l10n.helpSeeBanks,
    route: Routes.supportedBanks,
  ),
  (
    question: l10n.helpFaq6Q,
    topic: l10n.helpTopic6,
    answer: l10n.helpFaq6A,
    action: l10n.helpAddPayment,
    route: Routes.add,
  ),
];

/// A question's row, leading to its page.
Widget _faqRow(BuildContext context, List<_Faq> faqs, int i) => ListRow(
  title: faqs[i].question,
  titleMaxLines: null,
  chevron: true,
  onTap: () => context.push(Routes.helpTopicOf(i)),
);

class HelpPage extends ConsumerWidget {
  const HelpPage({super.key});

  /// A topic's button, read out as its whole question.
  Widget _topic(BuildContext context, List<_Faq> faqs, int i) => Semantics(
    button: true,
    label: faqs[i].question,
    excludeSemantics: true,
    onTap: () => context.push(Routes.helpTopicOf(i)),
    child: FincyButton(
      label: faqs[i].topic,
      kind: FincyButtonKind.secondary,
      onPressed: () => context.push(Routes.helpTopicOf(i)),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final faqs = _faqs(l10n, ios: ios);
    return ProfileFrame(
      title: l10n.helpShortTitle,
      children: [
        SilkPanel(
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.s48),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: FrameTokens.posterMaxScale,
                  child: Text(
                    l10n.helpHero,
                    style: FincyType.say34.copyWith(
                      color: context.fincyColors.text,
                    ),
                  ),
                ),
                for (var i = 0; i < faqs.length; i += 2) ...[
                  const SizedBox(height: Space.s8),
                  ButtonPair(
                    secondary: _topic(context, faqs, i),
                    primary: _topic(context, faqs, i + 1),
                  ),
                ],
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
      ],
    );
  }
}

/// One question: the start of the answer large on silk with a way to act on
/// it, the rest under it, and the other questions.
class HelpTopicPage extends ConsumerWidget {
  const HelpTopicPage({super.key, required this.topic});

  final int topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ios = ref.watch(platformProvider) == TargetPlatform.iOS;
    final faqs = _faqs(l10n, ios: ios);
    if (topic < 0 || topic >= faqs.length) return const HelpPage();
    final faq = faqs[topic];
    // The answer's own words: its first sentence leads, the rest follows.
    final end = faq.answer.indexOf('. ');
    final lead = end < 0 ? faq.answer : faq.answer.substring(0, end + 1);
    final rest = end < 0 ? '' : faq.answer.substring(end + 2);
    return ProfileFrame(
      title: l10n.helpShortTitle,
      children: [
        SilkPanel(
          child: Builder(
            builder: (context) {
              final ink = context.fincyColors.text;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      faq.question,
                      style: FincyType.body.copyWith(color: ink),
                    ),
                  ),
                  const SizedBox(height: Space.s48),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: FrameTokens.posterMaxScale,
                    child: Text(
                      lead,
                      style: FincyType.say34.copyWith(color: ink),
                    ),
                  ),
                  if (faq.action != null) ...[
                    const SizedBox(height: Space.s24),
                    FincyButton(
                      label: faq.action!,
                      onPressed: () => context.push(faq.route!),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          Text(
            rest,
            style: FincyType.p.copyWith(color: context.fincyColors.text),
          ),
        ],
        RowGroup(
          title: l10n.helpOther,
          rows: [
            for (var i = 0; i < faqs.length; i++)
              if (i != topic) _faqRow(context, faqs, i),
          ],
        ),
      ],
    );
  }
}
