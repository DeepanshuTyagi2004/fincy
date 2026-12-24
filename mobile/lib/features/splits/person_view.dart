import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pending_people.dart';
import 'people_repository.dart';
import 'splits_repository.dart';

/// One counterpart with what is owed, from the server balance or, for a
/// person not on Fincy yet, from this device.
class PersonView {
  const PersonView({
    required this.id,
    required this.name,
    required this.hue,
    required this.net,
    this.phone,
    this.history = const [],
    this.cancelsOut = false,
  });

  final String id;
  final String name;
  final String? hue;

  /// Positive: they owe the user.
  final int net;

  /// Set for a person not on Fincy yet.
  final String? phone;
  final List<PendingEntry> history;

  bool get pending => phone != null;

  /// Debts in different groups that add up to nothing: there is no money to
  /// move, but settling still closes them.
  final bool cancelsOut;

  /// The same person with nothing owed: no longer in the balances.
  PersonView settled() => PersonView(
    id: id,
    name: name,
    hue: hue,
    net: 0,
    phone: phone,
    history: history,
  );

  /// A deleted account has no name: [fallback] stands in.
  PersonView named(String fallback) => name.isNotEmpty
      ? this
      : PersonView(
          id: id,
          name: fallback,
          hue: hue,
          net: net,
          phone: phone,
          history: history,
          cancelsOut: cancelsOut,
        );
}

/// Which person to show, and in which group: [groupId] set means the net is
/// that group's, as on the group page, not the global net.
typedef PersonKey = ({String id, String? groupId});

/// The person with [PersonKey.id], settled or not; null when the user shares
/// nothing with them.
final personViewProvider = FutureProvider.family<PersonView?, PersonKey>((
  ref,
  key,
) async {
  final id = key.id;
  if (id.startsWith(pendingIdPrefix)) {
    final state = await ref.watch(pendingPeopleProvider.future);
    final member = state.member(id);
    if (member == null) return null;
    return PersonView(
      id: id,
      name: member.name,
      hue: null,
      net: state.net(id),
      phone: member.phone,
      history: [
        for (final e in state.entries.reversed)
          if (e.memberId == id) e,
      ],
    );
  }
  final groupId = key.groupId;
  final balances = groupId == null
      ? await ref.watch(balancesProvider.future)
      : (await ref.watch(groupDetailProvider(groupId).future)).balances;
  for (final b in balances) {
    if (b.userId == id) {
      return PersonView(id: id, name: b.name, hue: b.orbHue, net: b.netPaise);
    }
  }
  // `/balances` leaves out a total of zero; its open parts are still here.
  if (groupId == null) {
    for (final b in await ref.watch(balanceBreakdownProvider.future)) {
      if (b.userId == id && b.netPaise == 0) {
        return PersonView(
          id: id,
          name: b.name,
          hue: b.orbHue,
          net: 0,
          cancelsOut: true,
        );
      }
    }
  }
  // Nothing owed: the page still opens for someone the user shares a group,
  // a connection or history with (#41).
  final known = [
    if (groupId != null)
      ...(await ref.watch(groupDetailProvider(groupId).future)).members,
    ...await ref.watch(peopleProvider.future),
  ];
  for (final m in known) {
    if (m.userId == id) {
      return PersonView(id: id, name: m.name, hue: m.orbHue, net: 0);
    }
  }
  // Someone who left, disconnected or deleted is only in the history.
  final history = (userId: id, groupId: groupId);
  if ((await ref.watch(personSplitsProvider(history).future)).items.isEmpty &&
      (await ref.watch(
        personSettlementsProvider(history).future,
      )).items.isEmpty) {
    return null;
  }
  return PersonView(id: id, name: '', hue: null, net: 0);
}, retry: (_, _) => null);
