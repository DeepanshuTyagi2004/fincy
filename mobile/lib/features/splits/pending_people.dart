import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/auth/auth_state.dart';
import '../../app/key_store.dart';
import '../../app/local_data.dart';
import '../../app/providers.dart';
import 'phone_number.dart';
import 'split_math.dart' show openPaise;
import 'splits_models.dart';
import 'splits_repository.dart';

/// Someone who is not on Fincy yet. Kept on this device only: the name and
/// phone number never go to the server (decisions #21, #25).
class PendingMember {
  const PendingMember({
    required this.id,
    required this.name,
    required this.phone,
  });

  factory PendingMember.fromJson(Map<String, Object?> json) => PendingMember(
    id: json['id']! as String,
    name: json['name']! as String,
    phone: json['phone']! as String,
  );

  final String id;
  final String name;
  final String phone;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'phone': phone};
}

/// One amount between the user and a pending member: positive means they owe
/// the user. A settlement is an entry with the opposite sign.
class PendingEntry {
  const PendingEntry({
    required this.memberId,
    required this.paise,
    required this.note,
    required this.at,
    this.settlement = false,
  });

  factory PendingEntry.fromJson(Map<String, Object?> json) => PendingEntry(
    memberId: json['memberId']! as String,
    paise: json['paise']! as int,
    note: json['note'] as String?,
    at: DateTime.parse(json['at']! as String),
    settlement: json['settlement'] as bool? ?? false,
  );

  final String memberId;
  final int paise;
  final String? note;
  final DateTime at;

  /// A settle-up, not an expense. False for entries saved before this.
  final bool settlement;

  Map<String, Object?> toJson() => {
    'memberId': memberId,
    'paise': paise,
    'note': note,
    'at': at.toUtc().toIso8601String(),
    'settlement': settlement,
  };
}

class PendingState {
  const PendingState({
    this.members = const [],
    this.entries = const [],
    this.groups = const {},
  });

  final List<PendingMember> members;
  final List<PendingEntry> entries;

  /// Server group id -> ids of pending members of that group (device only).
  final Map<String, List<String>> groups;

  List<PendingMember> inGroup(String groupId) => [
    for (final m in members)
      if ((groups[groupId] ?? const []).contains(m.id)) m,
  ];

  PendingMember? member(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  int net(String memberId) => openPaise(
    entries
        .where((e) => e.memberId == memberId)
        .fold(0, (sum, e) => sum + e.paise),
  );
}

/// Ids of pending members start with this; server ids are UUIDs.
const pendingIdPrefix = 'p-';

/// Reads and writes one user's [PendingState] as JSON in the secure key
/// store, under `pending_people_<userId>`. Every key written is listed in an
/// index so [wipeAll] can erase them all: the Keychain survives a reinstall
/// and the store cannot list keys.
class PendingStore {
  const PendingStore(this._keys, this.userId);

  static const _prefix = 'pending_people_';
  static const _index = 'pending_people_index';
  final KeyStore _keys;
  final String userId;

  String get _name => '$_prefix$userId';

  Future<PendingState> read() async {
    try {
      final bytes = await _keys.read(_name);
      if (bytes == null) return const PendingState();
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      return PendingState(
        members: [
          for (final m in json['members']! as List<Object?>)
            PendingMember.fromJson(m! as Map<String, Object?>),
        ],
        entries: [
          for (final e in json['entries']! as List<Object?>)
            PendingEntry.fromJson(e! as Map<String, Object?>),
        ],
        groups: {
          for (final e
              in ((json['groups'] ?? const <String, Object?>{})
                      as Map<String, Object?>)
                  .entries)
            e.key: [for (final id in e.value! as List<Object?>) id! as String],
        },
      );
    } on Object {
      // Unreadable or corrupt: start empty rather than block the screen.
      return const PendingState();
    }
  }

  Future<void> write(PendingState state) async {
    final names = await _names(_keys);
    if (!names.contains(_name)) {
      await _keys.write(_index, utf8.encode(jsonEncode([...names, _name])));
    }
    await _keys.write(
      _name,
      utf8.encode(
        jsonEncode({
          'members': [for (final m in state.members) m.toJson()],
          'entries': [for (final e in state.entries) e.toJson()],
          'groups': state.groups,
        }),
      ),
    );
  }

  static Future<List<String>> _names(KeyStore keys) async {
    try {
      final bytes = await keys.read(_index);
      if (bytes == null || bytes.isEmpty) return const [];
      return [
        for (final n in jsonDecode(utf8.decode(bytes)) as List<Object?>)
          n! as String,
      ];
    } on Object {
      return const [];
    }
  }

  /// Erases every user's pending people on this device: at sign-out, account
  /// delete and a fresh install. Best effort: a store that fails is left.
  static Future<void> wipeAll(KeyStore keys) async {
    try {
      final names = await _names(keys);
      if (names.isEmpty) return;
      for (final name in names) {
        await keys.write(name, const []);
      }
      await keys.write(_index, const []);
    } on Object {
      // Nothing more can be done; the next start wipes again.
    }
  }
}

/// Erases all pending people from the device (see [PendingStore.wipeAll]).
Future<void> wipePendingPeople(KeyStore keys) => PendingStore.wipeAll(keys);

/// Whose pending people these are: the user id the sign-in saved as the owner
/// of this phone's data, read from the key store, so it never needs the
/// network. A phone that signed in before the owner was saved falls back to
/// `/v1/me` once and saves the answer. Signing out drops it.
final pendingOwnerProvider = FutureProvider<String>((ref) async {
  ref.watch(authStateProvider.select((s) => s is SignedOut));
  final owner = await readDataOwner(ref.watch(keyStoreProvider));
  if (owner != null) return owner;
  final me = await ref.watch(meIdProvider.future);
  await writeDataOwner(ref, me);
  return me;
}, retry: (_, _) => null);

class PendingNotifier extends AsyncNotifier<PendingState> {
  @override
  Future<PendingState> build() async {
    final me = await ref.watch(pendingOwnerProvider.future);
    return PendingStore(ref.watch(keyStoreProvider), me).read();
  }

  /// The store as it is now: the popup engine writes the same store, so the
  /// in-memory state may be stale, and a write built on it would lose people.
  Future<PendingState> _current() async {
    final me = await ref.read(pendingOwnerProvider.future);
    return PendingStore(ref.read(keyStoreProvider), me).read();
  }

  Future<PendingMember> add(String name, String phone) async {
    final current = await _current();
    final member = PendingMember(
      id: '$pendingIdPrefix${const Uuid().v4()}',
      name: name.trim(),
      phone: normalizeIndianPhone(phone.trim()) ?? phone.trim(),
    );
    await _save(
      PendingState(
        members: [...current.members, member],
        entries: current.entries,
        groups: current.groups,
      ),
    );
    return member;
  }

  /// Adds amounts (and settlements) for pending members in one write.
  Future<void> addEntries(List<PendingEntry> added) async {
    if (added.isEmpty) return;
    final current = await _current();
    await _save(
      PendingState(
        members: current.members,
        entries: [...current.entries, ...added],
        groups: current.groups,
      ),
    );
  }

  /// Takes one entry off this device (the first that matches).
  Future<void> removeEntry(PendingEntry entry) async {
    final current = await _current();
    final entries = [...current.entries];
    final i = entries.indexWhere(
      (e) =>
          e.memberId == entry.memberId &&
          e.paise == entry.paise &&
          e.note == entry.note &&
          e.at == entry.at,
    );
    if (i < 0) return;
    entries.removeAt(i);
    await _save(
      PendingState(
        members: current.members,
        entries: entries,
        groups: current.groups,
      ),
    );
  }

  /// Removes a person kept only on this phone: the member, every entry with
  /// them and their place in any group (#191).
  Future<void> removeMember(String memberId) async {
    final current = await _current();
    await _save(
      PendingState(
        members: [
          for (final m in current.members)
            if (m.id != memberId) m,
        ],
        entries: [
          for (final e in current.entries)
            if (e.memberId != memberId) e,
        ],
        groups: {
          for (final g in current.groups.entries)
            g.key: [
              for (final id in g.value)
                if (id != memberId) id,
            ],
        },
      ),
    );
  }

  /// Puts pending members into a server group, on this device only.
  Future<void> addToGroup(String groupId, List<String> memberIds) async {
    if (memberIds.isEmpty) return;
    final current = await _current();
    await _save(
      PendingState(
        members: current.members,
        entries: current.entries,
        groups: {...current.groups, groupId: memberIds},
      ),
    );
  }

  Future<void> _save(PendingState next) async {
    final me = await ref.read(pendingOwnerProvider.future);
    await PendingStore(ref.read(keyStoreProvider), me).write(next);
    state = AsyncData(next);
  }
}

final pendingPeopleProvider =
    AsyncNotifierProvider<PendingNotifier, PendingState>(PendingNotifier.new);

/// The summary to show, or null. Riverpod keeps the last data on an error, so a
/// failed refresh must not show it (#95); a plain reload keeps the last figure
/// (#115).
BalanceSummary? shownSummary(AsyncValue<BalanceSummary> summary) =>
    summary.hasError ? null : summary.value;

/// What friends owe you this month: the server total plus the legacy
/// device-only people (#21). Null until both have loaded, so neither screen
/// shows a half figure. The Splits header and the Home chip both call this
/// with the same two providers' values (a derived provider would rebuild
/// during a tab switch).
int? owedToYouTotal(BalanceSummary? summary, PendingState? pending) {
  if (summary == null || pending == null) return null;
  var local = 0;
  for (final m in pending.members) {
    final net = pending.net(m.id);
    if (net > 0) local += net;
  }
  return summary.owedToYou + local;
}

/// What you owe friends, put together like [owedToYouTotal].
int? youOweTotal(BalanceSummary? summary, PendingState? pending) {
  if (summary == null || pending == null) return null;
  return pending.members
      .map((m) => pending.net(m.id))
      .where((net) => net < 0)
      .fold<int>(summary.youOwe, (sum, net) => sum - net);
}
