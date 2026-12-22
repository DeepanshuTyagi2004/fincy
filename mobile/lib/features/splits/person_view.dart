import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pending_people.dart';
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
  bool get cancelsOut => !pending && net == 0;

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
        );
}

/// Which person to show, and in which group: [groupId] set means the net is
/// that group's, as on the group page, not the global net.
typedef PersonKey = ({String id, String? groupId});

/// The person with [PersonKey.id], or null when there is no balance with them.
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
  if (groupId != null) return null;
  // `/balances` leaves out a total of zero; its open parts are still here.
  for (final b in await ref.watch(balanceBreakdownProvider.future)) {
    if (b.userId == id && b.netPaise == 0) {
      return PersonView(id: id, name: b.name, hue: b.orbHue, net: 0);
    }
  }
  return null;
}, retry: (_, _) => null);
