import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show HandledHow;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_exception.dart';
import '../../app/providers.dart';
import 'pending_people.dart';
import 'person_view.dart';
import 'settle_tries.dart';
import 'settlement_link.dart';
import 'split_detail_sheet.dart' show splitDetailProvider;
import 'split_link.dart';
import 'split_snapshot.dart';
import 'splits_models.dart';
import 'splits_repository.dart';

final splitSaverProvider = Provider<SplitSaver>(SplitSaver.new);

/// Saves a split or settle-up, then writes what this phone keeps about it.
/// It lives outside the forms: closing the drawer or leaving the page while
/// the request runs must not lose the link to the payment, and a disposed
/// widget has no `ref` to write it with.
class SplitSaver {
  SplitSaver(this._ref);

  final Ref _ref;

  /// Creates the split, or edits [editing]. [txnId] is the payment being
  /// split and [used] the group and people picked. [meId] is null when it is
  /// not known: then no payment share is written.
  Future<SplitOutcome> split(
    SplitRequest request, {
    required Expense? editing,
    required String clientId,
    required int? txnId,
    required String? meId,
    required List<String> used,
  }) async {
    final repo = _ref.read(splitsRepositoryProvider);
    // An edit changes a split already counted: no ticket, no countdown.
    final SplitOutcome outcome = editing != null
        ? SplitSaved(await repo.updateSplit(editing, request))
        : await repo.createSplit(request, clientId: clientId);
    if (outcome case SplitSaved(expense: final saved)) {
      invalidateSplitsData(_ref.invalidate);
      if (editing != null) _ref.invalidate(splitDetailProvider(editing.id));
      if (meId != null) {
        // Never throws: the split is saved either way.
        await linkShare(
          _ref.read(engineProvider),
          txnId: txnId,
          saved: saved,
          meId: meId,
        );
      }
      unawaited(
        _ref
            .read(splitSnapshotProvider.notifier)
            .markUsed(used, _ref.read(nowProvider)),
      );
      if (txnId != null) {
        // The split is saved: a failure here must not look like one, or
        // the user would save it twice. The card stays and can be sorted.
        try {
          await _ref.read(engineProvider).markHandled(txnId, HandledHow.split);
        } on Object {
          // Swallowed on purpose, see above.
        }
      }
    }
    return outcome;
  }

  /// Records a settle-up with [person]: on the server for a Fincy user (and
  /// links the payment [txnId] to it), on this device for anyone else. [paid]:
  /// the user paid them. [clientId] is the form's id; an earlier try for this
  /// person with no answer is sent with its own instead ([SettleTries]).
  Future<void> settle(
    PersonView person, {
    required String? groupId,
    required int paise,
    required bool paid,
    required DateTime day,
    required String? note,
    required String clientId,
    required int? txnId,
  }) async {
    if (person.pending) {
      await _ref.read(pendingPeopleProvider.notifier).addEntries([
        PendingEntry(
          memberId: person.id,
          paise: paid ? paise : -paise,
          note: null,
          at: _ref.read(nowProvider),
        ),
      ]);
    } else {
      final repo = _ref.read(splitsRepositoryProvider);
      final tries = SettleTries(_ref.read(keyStoreProvider));
      final id = await tries.idFor(person.id, fresh: clientId);
      final Settlement saved;
      try {
        saved = await repo.settle(
          withUserId: person.id,
          paise: paise,
          paid: paid,
          groupId: groupId,
          occurredOn: day,
          note: note,
          clientId: id,
        );
      } on ApiException catch (e) {
        if (answersClientId(e)) await tries.forget(person.id);
        rethrow;
      }
      await tries.forget(person.id);
      // Saved: a failed link never fails it. A retry can be answered with a
      // settle-up deleted since: nothing to link then.
      if (txnId != null && !saved.deleted) {
        await linkSettlement(
          _ref.read(engineProvider),
          txnId: txnId,
          settlementId: saved.id,
          settledPaise: paise,
        );
      }
    }
    invalidateSplitsData(_ref.invalidate);
    _ref.invalidate(personViewProvider((id: person.id, groupId: groupId)));
  }
}
