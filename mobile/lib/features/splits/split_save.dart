import 'dart:async';

import 'dart:convert';
import 'dart:math' show min;

import 'package:fincy_engine/fincy_engine.dart' show HandledHow, Paise;
import 'package:flutter/foundation.dart' show ValueChanged;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/api/api_exception.dart';
import '../../app/providers.dart';
import 'pending_people.dart';
import 'person_view.dart';
import 'save_tries.dart';
import 'settlement_link.dart';
import 'split_detail_sheet.dart' show splitDetailProvider;
import 'split_link.dart';
import 'split_snapshot.dart';
import 'splits_models.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart' show isAlreadySaved;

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
  /// not known: then no payment share is written. [clientId] is the form's id;
  /// the one actually sent is given to [onClientId], for the form to keep.
  Future<SplitOutcome> split(
    SplitRequest request, {
    required Expense? editing,
    required String clientId,
    required ValueChanged<String> onClientId,
    required int? txnId,
    required String? meId,
    required List<String> used,
  }) async {
    final repo = _ref.read(splitsRepositoryProvider);
    // An edit changes a split already counted: no ticket, no countdown.
    final SplitOutcome outcome = editing != null
        ? SplitSaved(await repo.updateSplit(editing, request))
        : await _createOnce(
            request,
            clientId: clientId,
            onClientId: onClientId,
            txnId: txnId,
          );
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

  /// Creates the split under the id of an earlier try of the same split that
  /// had no answer ([SaveTries]), else under [clientId].
  Future<SplitOutcome> _createOnce(
    SplitRequest request, {
    required String clientId,
    required ValueChanged<String> onClientId,
    required int? txnId,
  }) async {
    final repo = _ref.read(splitsRepositoryProvider);
    final tries = SaveTries(_ref.read(keyStoreProvider));
    final key = splitTryKey(request, txnId: txnId);
    Future<SplitOutcome> send(String fresh) async {
      final id = await tries.idFor(key, fresh: fresh);
      onClientId(id);
      try {
        final outcome = await repo.createSplit(request, clientId: id);
        // A countdown is followed at once by the same split, with its ticket.
        if (outcome is! SplitNeedsCountdown) await tries.forget(id);
        return outcome;
      } on ApiException catch (e) {
        if (answersClientId(e)) await tries.forget(id);
        rethrow;
      }
    }

    final outcome = await send(clientId);
    // The earlier try got through and was deleted since: save it again.
    if (outcome case SplitSaved(expense: Expense(deleted: true))) {
      return send(const Uuid().v4());
    }
    return outcome;
  }

  static String _sentAs(int paise, bool paid, String? groupId, DateTime day) =>
      jsonEncode([
        paise,
        paid,
        groupId,
        day.toIso8601String().substring(0, 10),
      ]);

  /// Finds the settle-up an earlier try of [id] saved, by what was sent, and
  /// links [parts] to it, cut to what it settles. The id is forgotten once the
  /// server was asked; with no answer it stays, so the next try looks again.
  Future<bool> _linkEarlier(
    PersonView person,
    SaveTries tries,
    String id,
    Map<int, Paise> parts,
  ) async {
    final sent = await tries.sentWith(id);
    final engine = _ref.read(engineProvider);
    try {
      final me = await _ref.read(meIdProvider.future);
      final page = await _ref
          .read(splitsRepositoryProvider)
          .settlements(withUserId: person.id);
      var linked = false;
      // Newest first.
      for (final s in page.items) {
        if (s.deleted ||
            s.createdBy != me ||
            !sent.contains(
              _sentAs(s.paise, s.paid ?? false, s.groupId, s.occurredOn),
            ) ||
            (await engine.paymentsForSettlement(s.linkId)).isNotEmpty) {
          continue;
        }
        var left = s.paise;
        linked = await linkSettlement(
          engine,
          settlementId: s.linkId,
          parts: {
            for (final MapEntry(:key, :value) in parts.entries)
              if (left > 0)
                key: Paise(() {
                  final part = min(value.value, left);
                  left -= part;
                  return part;
                }()),
          },
        );
        break;
      }
      await tries.forget(id);
      return linked;
    } on Object {
      return false;
    }
  }

  /// Records a settle-up with [person]: on the server for a Fincy user (and
  /// links the payments in [parts] to it, on this phone only), on this device
  /// for anyone else. [paid]: the user paid them. [clientId] is the form's id;
  /// an earlier try for this person with no answer is sent with its own instead
  /// ([SaveTries]). Returns what the server saved, for an undo; null for a
  /// person not on Fincy.
  Future<Settlement?> settle(
    PersonView person, {
    required String? groupId,
    required int paise,
    required bool paid,
    required DateTime day,
    required String? note,
    required String clientId,
    Map<int, Paise> parts = const {},
  }) async {
    Settlement? made;
    if (person.pending) {
      await _ref.read(pendingPeopleProvider.notifier).addEntries([
        PendingEntry(
          memberId: person.id,
          paise: paid ? paise : -paise,
          note: null,
          at: _ref.read(nowProvider),
          settlement: true,
        ),
      ]);
    } else {
      final repo = _ref.read(splitsRepositoryProvider);
      final tries = SaveTries(_ref.read(keyStoreProvider));
      final id = await tries.idFor(person.id, fresh: clientId);
      if (parts.isNotEmpty) {
        await tries.sent(id, _sentAs(paise, paid, groupId, day));
      }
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
        if (isAlreadySaved(e) && parts.isNotEmpty) {
          // The earlier try was saved and its payments never linked.
          final linked = await _linkEarlier(person, tries, id, parts);
          throw AlreadySettled(linked: linked);
        }
        if (answersClientId(e)) await tries.forget(id);
        rethrow;
      }
      made = saved;
      // Saved: a failed link never fails it. A retry can be answered with a
      // settle-up deleted since: nothing to link then.
      if (parts.isNotEmpty && !saved.deleted) {
        await linkSettlement(
          _ref.read(engineProvider),
          settlementId: saved.linkId,
          parts: parts,
        );
      }
      // Only now: killed before this, the next try sends the same id and
      // links again.
      await tries.forget(id);
    }
    invalidateSplitsData(_ref.invalidate);
    _ref.invalidate(personViewProvider((id: person.id, groupId: groupId)));
    return made;
  }
}

/// The server already holds an earlier try of this settle-up. [linked]: the
/// payments could be linked to it.
class AlreadySettled implements Exception {
  const AlreadySettled({required this.linked});

  final bool linked;
}
