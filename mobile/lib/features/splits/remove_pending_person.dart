import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/confirm_dialog.dart';
import 'pending_people.dart';

/// Asks, then removes someone kept only on this phone with every entry and
/// group place they have (#191). True when removed; cancel changes nothing.
Future<bool> removePendingPerson(
  BuildContext context,
  WidgetRef ref, {
  required String id,
  required String name,
}) async {
  final l10n = AppLocalizations.of(context);
  final state = await ref.read(pendingPeopleProvider.future);
  final count = state.entries.where((e) => e.memberId == id).length;
  if (!context.mounted) return false;
  final ok = await confirmDestructive(
    context,
    title: l10n.splitsRemovePersonTitle(name),
    goes: l10n.personRemoveGoes(name, count),
    note: l10n.personRemoveNote,
    confirmLabel: l10n.splitsRemovePersonConfirm,
    cancelLabel: l10n.cancel,
  );
  if (!ok) return false;
  await ref.read(pendingPeopleProvider.notifier).removeMember(id);
  return true;
}
