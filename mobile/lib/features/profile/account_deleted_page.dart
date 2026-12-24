import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/frame_tokens.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import 'profile_frame.dart';

/// Shown once, right after the account and this phone's data were deleted.
/// It holds no data of the person who left.
class AccountDeletedPage extends StatelessWidget {
  const AccountDeletedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyScaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.s12),
          children: besideCards([
            CoverCard(
              pigment: Pigments.plain,
              child: Builder(
                builder: (context) {
                  final ink = context.fincyColors.text;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.accountDeletedHead,
                        style: FincyType.body.copyWith(color: ink),
                      ),
                      const SizedBox(height: ProfileTokens.farewellGap),
                      Semantics(
                        header: true,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: FrameTokens.posterMaxScale,
                          child: Text(
                            l10n.accountDeletedTitle,
                            style: FincyType.n74.copyWith(color: ink),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      Text(
                        l10n.accountDeletedBody,
                        style: FincyType.p.copyWith(color: ink),
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        l10n.accountDeletedShared,
                        style: FincyType.p.copyWith(color: ink),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: Space.s24),
            FincyButton(
              label: l10n.accountDeletedStart,
              onPressed: () => context.go(Routes.signIn),
            ),
            // Signing in with a new number or address makes the account.
            FincyButton(
              label: l10n.accountDeletedNew,
              kind: FincyButtonKind.text,
              onPressed: () => context.go(Routes.signIn),
            ),
          ]),
        ),
      ),
    );
  }
}
