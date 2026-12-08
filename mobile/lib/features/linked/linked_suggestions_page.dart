import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/states.dart';
import 'link_suggestion_card.dart';
import 'linked_providers.dart';

/// Every group of payments still waiting for an answer, newest first, one
/// card each (#105); an answered one leaves the list.
class LinkedSuggestionsPage extends ConsumerWidget {
  const LinkedSuggestionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final all = ref.watch(linkSuggestionsProvider);
    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.linkedGroupTitle),
          Expanded(
            child: all.when(
              loading: () => LoadingState(message: l10n.homeLoading),
              error: (_, _) => ErrorState(
                title: l10n.homeErrorTitle,
                message: l10n.homeErrorMessage,
                actionLabel: l10n.homeErrorRetry,
                onAction: () => ref.invalidate(linkSuggestionsProvider),
                pinAction: true,
              ),
              data: (groups) => groups.isEmpty
                  ? EmptyState(
                      title: l10n.linkedGroupTitle,
                      message: l10n.linkedNoSuggestions,
                    )
                  : ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        Space.screen,
                        Space.s16,
                        Space.screen,
                        FincyContentInset.of(context) + Space.s16,
                      ),
                      itemCount: groups.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: Space.s12),
                      itemBuilder: (context, i) {
                        final s = groups[i];
                        return LinkSuggestionCard(
                          key: ValueKey(s.id),
                          suggestion: s,
                          onClub: (ids) => answerLink(
                            context,
                            ref,
                            (e) => e.clubGroup(s.id, memberTxnIds: ids),
                          ),
                          onKeepSeparate: () => answerLink(
                            context,
                            ref,
                            (e) => e.keepSeparate(s.id),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
