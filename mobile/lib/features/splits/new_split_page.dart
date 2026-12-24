import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import 'split_detail_sheet.dart' show showSplitDetail;
import 'split_form.dart';
import 'splits_widgets.dart';

export 'split_form.dart' show SplitNewArgs;

/// The full-screen split: a header over the [SplitForm]. Goes back (or to the
/// Splits tab when opened directly) once the split is saved.
class NewSplitPage extends StatelessWidget {
  const NewSplitPage({super.key, this.args = const SplitNewArgs()});

  final SplitNewArgs args;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsNewTitle),
          Expanded(
            child: SplitForm(
              args: args,
              onDone: (_) => leave(context),
              onViewSplit: (id) {
                // This page is gone once left: open over what is under it.
                final root = Navigator.of(context, rootNavigator: true);
                leave(context);
                // After this page has left: a sheet opened before would
                // leave with it.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (root.mounted) showSplitDetail(root.context, id);
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
