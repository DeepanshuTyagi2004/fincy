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
}

/// The person with [id], or null when there is no balance with them.
final personViewProvider = FutureProvider.family<PersonView?, String>((
  ref,
  id,
) async {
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
  for (final b in await ref.watch(balancesProvider.future)) {
    if (b.userId == id) {
      return PersonView(id: id, name: b.name, hue: b.orbHue, net: b.netPaise);
    }
  }
  return null;
}, retry: (_, _) => null);
