import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/fincy_bottom_sheet.dart';
import 'split_detail_sheet.dart' show showSplitDetail;
import 'split_form.dart';
import 'splits_models.dart';

/// Opens the split drawer: the one form every in-app split uses, as a bottom
/// sheet over the screen that asked. With [editing] it starts from that saved
/// split and saves an edit. Returns how it ended, or null when the user
/// dismissed it (swipe down, tap outside).
Future<SplitResult?> showSplitDrawer(
  BuildContext context,
  SplitNewArgs args, {
  Expense? editing,
}) async {
  // The receipt can be swiped away, which pops with no result.
  var saved = false;
  final result = await showFincyBottomSheet<SplitResult>(
    context,
    framed: false,
    // Swipe down leaves even with the number pad open, which holds Back.
    builder: (sheet) => FincySheetDismiss(
      onDismiss: () => Navigator.of(sheet).pop(),
      child: SplitForm(
        args: args,
        editing: editing,
        host: SplitFormHost.sheet,
        onDone: (result) => Navigator.of(sheet).pop(result),
        onSaved: () => saved = true,
        onViewSplit: (id) {
          Navigator.of(sheet).pop(SplitResult.saved);
          if (context.mounted) showSplitDetail(context, id);
        },
        // The paywall is a screen of the app: close the drawer, then go there.
        onOpenApp: (route) {
          Navigator.of(sheet).pop(SplitResult.cancelled);
          if (context.mounted) context.push(route);
        },
      ),
    ),
  );
  return result ?? (saved ? SplitResult.saved : null);
}
