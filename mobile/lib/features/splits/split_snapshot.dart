import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/key_store.dart';
import '../../app/providers.dart';
import 'pending_people.dart';
import 'people_repository.dart' show peopleProvider;
import 'splits_models.dart';
import 'split_usage.dart';
import 'splits_repository.dart';

/// Most people and groups one saved copy keeps; a bigger list is cut on write.
const _maxPeople = 200;
const _maxGroups = 50;

/// An encrypted, on-device copy of what the split form needs to draw itself at
/// once: the user's id, their groups, the people they split with and the
/// members of groups already opened. It holds names and orb colours only: no
/// balance, no phone number. The popup draws from it and refreshes quietly.
class SplitSnapshot {
  const SplitSnapshot({
    required this.meId,
    required this.groups,
    required this.people,
    required this.groupMembers,
    this.lastUsedAt = const {},
    this.useCount = const {},
  });

  factory SplitSnapshot.fromJson(Map<String, Object?> json) {
    List<Member> members(Object? list) => [
      for (final m in list! as List<Object?>)
        Member.fromJson(m! as Map<String, Object?>),
    ];
    return SplitSnapshot(
      meId: json['meId']! as String,
      groups: [
        for (final g in json['groups']! as List<Object?>)
          Group.fromJson(g! as Map<String, Object?>),
      ],
      people: members(json['people']),
      groupMembers: {
        for (final e in (json['groupMembers']! as Map<String, Object?>).entries)
          e.key: members(e.value),
      },
      lastUsedAt: {
        for (final e
            in (json['lastUsedAt'] as Map<String, Object?>? ?? const {})
                .entries)
          e.key: DateTime.parse(e.value! as String),
      },
      // Absent in copies saved before use counts existed.
      useCount: {
        for (final e
            in (json['useCount'] as Map<String, Object?>? ?? const {}).entries)
          e.key: e.value! as int,
      },
    );
  }

  final String meId;
  final List<Group> groups;
  final List<Member> people;
  final Map<String, List<Member>> groupMembers;

  /// When the user last split with each group or person (by id), so the form
  /// lists the ones used most recently first.
  final Map<String, DateTime> lastUsedAt;

  /// How many splits the user made with each group or person (by id).
  final Map<String, int> useCount;

  SplitUsage get usage => SplitUsage(lastUsedAt: lastUsedAt, counts: useCount);

  SplitSnapshot withUsage(
    Map<String, DateTime> lastUsedAt,
    Map<String, int> useCount,
  ) => SplitSnapshot(
    meId: meId,
    groups: groups,
    people: people,
    groupMembers: groupMembers,
    lastUsedAt: lastUsedAt,
    useCount: useCount,
  );

  Map<String, Object?> toJson() {
    Map<String, Object?> member(Member m) => {
      'userId': m.userId,
      'name': m.name,
      'orbHue': m.orbHue,
    };
    final kept = groups.take(_maxGroups).toList();
    final recent = lastUsedAt.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final keptUsed = recent.take(_maxPeople + _maxGroups).toList();
    return {
      'lastUsedAt': {
        for (final e in keptUsed) e.key: e.value.toUtc().toIso8601String(),
      },
      'useCount': {
        for (final e
            in (useCount.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value)))
                .take(_maxPeople + _maxGroups))
          e.key: e.value,
      },
      'meId': meId,
      'groups': [
        for (final g in kept)
          {
            'id': g.id,
            'name': g.name,
            'memberCount': g.memberCount,
            'photoFileId': g.photoFileId,
          },
      ],
      'people': [for (final m in people.take(_maxPeople)) member(m)],
      'groupMembers': {
        for (final g in kept)
          if (groupMembers[g.id] != null)
            g.id: [
              for (final m in groupMembers[g.id]!.take(_maxPeople)) member(m),
            ],
      },
    };
  }
}

/// Reads and writes one user's [SplitSnapshot] as JSON in the secure key
/// store, under `split_snapshot_<owner>`. Every key written is listed in an
/// index so [wipeAll] can erase them all (the Keychain survives a reinstall
/// and the store cannot list keys), the same way [PendingStore] does it.
class SplitSnapshotStore {
  const SplitSnapshotStore(this._keys, this.owner);

  static const _prefix = 'split_snapshot_';
  static const _index = 'split_snapshot_index';
  final KeyStore _keys;
  final String owner;

  String get _name => '$_prefix$owner';

  /// The saved copy, or null when there is none or it cannot be read.
  Future<SplitSnapshot?> read() async {
    try {
      final bytes = await _keys.read(_name);
      if (bytes == null || bytes.isEmpty) return null;
      return SplitSnapshot.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
      );
    } on Object {
      // Unreadable or corrupt: draw without a copy rather than block.
      return null;
    }
  }

  Future<void> write(SplitSnapshot snapshot) async {
    final names = await _names(_keys);
    if (!names.contains(_name)) {
      await _keys.write(_index, utf8.encode(jsonEncode([...names, _name])));
    }
    await _keys.write(_name, utf8.encode(jsonEncode(snapshot.toJson())));
  }

  /// Empties this owner's copy (an unlisted write is already indexed).
  Future<void> erase() => _keys.write(_name, const []);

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

  /// Erases every user's saved copy on this device: at sign-out, account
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

/// Erases every saved copy of the split data (see [SplitSnapshotStore.wipeAll]).
Future<void> wipeSplitSnapshots(KeyStore keys) =>
    SplitSnapshotStore.wipeAll(keys);

/// The saved copy of the signed-in user's split data (null: none yet). The
/// owner comes from the key store, so it never waits for the network.
class SplitSnapshotNotifier extends AsyncNotifier<SplitSnapshot?> {
  @override
  Future<SplitSnapshot?> build() async {
    final owner = await ref.watch(pendingOwnerProvider.future);
    return SplitSnapshotStore(ref.watch(keyStoreProvider), owner).read();
  }

  /// Keeps [snapshot] as the copy, only while it belongs to the owner of this
  /// phone's data (the owner is the user id, so it is `snapshot.meId`): a late
  /// save after a sign-out or a user switch writes nothing, or takes back
  /// what it wrote. Best effort: a store that fails leaves the old copy.
  Future<void> save(SplitSnapshot snapshot) async {
    try {
      final owner = await ref.read(pendingOwnerProvider.future);
      if (owner != snapshot.meId) return;
      final store = SplitSnapshotStore(ref.read(keyStoreProvider), owner);
      await store.write(snapshot);
      if (await ref.read(pendingOwnerProvider.future) != owner) {
        await store.erase();
        return;
      }
      state = AsyncData(snapshot);
    } on Object {
      // Nothing more can be done; the next refresh saves again.
    }
  }

  /// Adds the members of [groupId], read once its detail loaded, so the next
  /// popup shows that group's people at once. Does nothing without a copy or
  /// for a group the copy does not list, and skips a write that changes nothing.
  Future<void> rememberGroup(String groupId, List<Member> members) async {
    final SplitSnapshot? current;
    try {
      current = await future;
    } on Object {
      // No owner yet (offline, first run): nothing to add to.
      return;
    }
    if (current == null || !current.groups.any((g) => g.id == groupId)) return;
    final next = SplitSnapshot(
      meId: current.meId,
      groups: current.groups,
      people: current.people,
      groupMembers: {...current.groupMembers, groupId: members},
      lastUsedAt: current.lastUsedAt,
      useCount: current.useCount,
    );
    if (jsonEncode(next.toJson()) == jsonEncode(current.toJson())) return;
    await save(next);
  }

  /// Notes that the user just split with the group and the people in [ids]
  /// (ids of groups and of people), at [at], and counts one more use for each.
  /// Does nothing without a copy.
  Future<void> markUsed(Iterable<String> ids, DateTime at) async {
    final SplitSnapshot? current;
    try {
      current = await future;
    } on Object {
      // No owner yet (offline, first run): nothing to add to.
      return;
    }
    if (current == null) return;
    final used = ids.toSet();
    await save(
      current.withUsage(
        {...current.lastUsedAt, for (final id in used) id: at},
        {
          ...current.useCount,
          for (final id in used) id: current.usage.countOf(id) + 1,
        },
      ),
    );
  }
}

final splitSnapshotProvider =
    AsyncNotifierProvider<SplitSnapshotNotifier, SplitSnapshot?>(
      SplitSnapshotNotifier.new,
      retry: (_, _) => null,
    );

/// What the split form draws from: [fresh] values from the server, or the
/// saved copy until they land. [meId] is null when there is nothing to draw
/// from but [error]: the form then only offers people on this device.
class SplitData {
  const SplitData({
    required this.meId,
    required this.groups,
    required this.people,
    required this.groupMembers,
    required this.fresh,
    this.error,
    this.lastUsedAt = const {},
    this.useCount = const {},
  });

  final String? meId;
  final List<Group> groups;
  final List<Member> people;
  final Map<String, List<Member>> groupMembers;
  final bool fresh;

  /// See [SplitSnapshot.lastUsedAt].
  final Map<String, DateTime> lastUsedAt;

  /// See [SplitSnapshot.useCount].
  final Map<String, int> useCount;

  SplitUsage get usage => SplitUsage(lastUsedAt: lastUsedAt, counts: useCount);

  /// The first error of me, groups and people; null when none failed.
  final Object? error;
}

typedef _Server = ({String meId, List<Group> groups, List<Member> people});

/// The server's answer, once me, groups and people all have values.
final _serverSplitData = Provider<_Server?>((ref) {
  final me = ref.watch(meIdProvider);
  final groups = ref.watch(groupsProvider);
  final people = ref.watch(peopleProvider);
  if (!me.hasValue || !groups.hasValue || !people.hasValue) return null;
  return (
    meId: me.requireValue,
    groups: groups.requireValue,
    people: people.requireValue,
  );
});

/// Saves the copy each time the server's answer lands. Apart from
/// [splitDataProvider] so saving the copy does not re-run the listener.
final _snapshotWriter = Provider<void>((ref) {
  ref.listen(_serverSplitData, (_, server) async {
    if (server == null) return;
    final notifier = ref.read(splitSnapshotProvider.notifier);
    SplitSnapshot? known;
    try {
      known = await ref.read(splitSnapshotProvider.future);
    } on Object {
      // No readable copy: save without the members of earlier groups.
    }
    await notifier.save(
      SplitSnapshot(
        meId: server.meId,
        groups: server.groups,
        people: server.people,
        groupMembers: _knownMembers(known, server.groups),
        lastUsedAt: known?.lastUsedAt ?? const {},
        useCount: known?.useCount ?? const {},
      ),
    );
  }, fireImmediately: true);
});

Map<String, List<Member>> _knownMembers(
  SplitSnapshot? known,
  List<Group> groups,
) => {
  for (final g in groups)
    if (known?.groupMembers[g.id] != null) g.id: known!.groupMembers[g.id]!,
};

/// The split form's data: fresh server values when me, groups and people
/// all have values (and saves them as the copy); else the saved copy; else
/// loading. A failed refresh leaves the copy in place and carries the error.
final splitDataProvider = Provider<AsyncValue<SplitData>>((ref) {
  ref.watch(_snapshotWriter);
  final me = ref.watch(meIdProvider);
  final groups = ref.watch(groupsProvider);
  final people = ref.watch(peopleProvider);
  final server = ref.watch(_serverSplitData);
  final known = ref.watch(splitSnapshotProvider).value;
  final error = me.error ?? groups.error ?? people.error;
  if (server != null) {
    return AsyncData(
      SplitData(
        meId: server.meId,
        groups: server.groups,
        people: server.people,
        groupMembers: _knownMembers(known, server.groups),
        fresh: true,
        lastUsedAt: known?.lastUsedAt ?? const {},
        useCount: known?.useCount ?? const {},
      ),
    );
  }
  if (known != null) {
    return AsyncData(
      SplitData(
        meId: known.meId,
        groups: known.groups,
        people: known.people,
        groupMembers: known.groupMembers,
        fresh: false,
        error: error,
        lastUsedAt: known.lastUsedAt,
        useCount: known.useCount,
      ),
    );
  }
  if (error == null) return const AsyncLoading();
  return AsyncData(
    SplitData(
      meId: null,
      groups: const [],
      people: const [],
      groupMembers: const {},
      fresh: false,
      error: error,
    ),
  );
});
