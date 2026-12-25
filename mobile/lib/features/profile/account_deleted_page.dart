import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart' show platformProvider;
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
import 'profile_providers.dart' show DeleteOutcome;

/// Shown once, right after the account and this phone's data were deleted, or
/// the phone was signed out without the server confirming ([outcome]).
/// It holds no data of the person who left.
class AccountDeletedPage extends ConsumerWidget {
  const AccountDeletedPage({super.key, this.outcome = DeleteOutcome.deleted});

  final DeleteOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final deleted = outcome == DeleteOutcome.deleted;
    final body = switch (outcome) {
      DeleteOutcome.deleted => l10n.accountDeletedBody,
      DeleteOutcome.unconfirmed => l10n.accountUnconfirmedBody,
      DeleteOutcome.unconfirmedDataKept =>
        ref.watch(platformProvider) == TargetPlatform.iOS
            ? l10n.accountUnconfirmedKeptIos
            : l10n.accountUnconfirmedKept,
    };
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
                        deleted
                            ? l10n.accountDeletedHead
                            : l10n.accountUnconfirmedHead,
                        style: FincyType.body.copyWith(color: ink),
                      ),
                      const SizedBox(height: ProfileTokens.farewellGap),
                      Semantics(
                        header: true,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: FrameTokens.posterMaxScale,
                          child: Text(
                            deleted
                                ? l10n.accountDeletedTitle
                                : l10n.accountUnconfirmedTitle,
                            style: FincyType.n74.copyWith(color: ink),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      Text(body, style: FincyType.p.copyWith(color: ink)),
                      if (deleted) ...[
                        const SizedBox(height: Space.s8),
                        Text(
                          l10n.accountDeletedShared,
                          style: FincyType.p.copyWith(color: ink),
                        ),
                      ],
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
            if (deleted)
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
