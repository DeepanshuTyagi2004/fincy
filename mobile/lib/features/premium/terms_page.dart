import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/control_tap.dart';
import '../profile/profile_frame.dart' show EdgeCard, besideCards;

/// In-app terms: static placeholder text, labelled as such, until the legal
/// text is final. Opened from the paywall.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(
            title: l10n.termsTitle,
            backKey: const ValueKey('premium-back'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Space.s12,
                Space.s16,
                Space.s12,
                FincyContentInset.of(context) + Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: besideCards([
                  // Two sentences of the text below, in its own words.
                  EdgeCard(
                    child: _QuietCard(
                      child: Builder(
                        builder: (context) {
                          final card = context.fincyColors;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.termsSummaryTitle,
                                  style: FincyType.body.copyWith(
                                    color: card.soft,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.s48),
                              Text(
                                l10n.termsSummary,
                                style: FincyType.say26.copyWith(
                                  color: card.text,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s24),
                  Text(
                    l10n.termsPlaceholder,
                    style: text.labelLarge!.copyWith(color: colors.soft),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(l10n.termsBody, style: text.bodyLarge),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The flat card in the opposite colour to the page; its text turns with it.
class _QuietCard extends StatelessWidget {
  const _QuietCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.fincyColors.ask,
      borderRadius: BorderRadius.circular(Radii.card),
    ),
    child: OnAskCard(
      child: Padding(
        padding: const EdgeInsets.all(Space.screen),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}
