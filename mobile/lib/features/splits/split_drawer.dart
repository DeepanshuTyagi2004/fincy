import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/fincy_bottom_sheet.dart';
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
}) => showFincyBottomSheet<SplitResult>(
  context,
  framed: false,
  builder: (sheet) => SplitForm(
    args: args,
    editing: editing,
    host: SplitFormHost.sheet,
    onDone: (result) => Navigator.of(sheet).pop(result),
    // The paywall is a screen of the app: close the drawer, then go there.
    onOpenApp: (route) {
      Navigator.of(sheet).pop(SplitResult.cancelled);
      if (context.mounted) context.push(route);
    },
  ),
);
