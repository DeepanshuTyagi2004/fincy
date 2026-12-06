import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/key_store.dart';
import '../../app/providers.dart';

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
  });

  factory PendingEntry.fromJson(Map<String, Object?> json) => PendingEntry(
    memberId: json['memberId']! as String,
    paise: json['paise']! as int,
    note: json['note'] as String?,
    at: DateTime.parse(json['at']! as String),
  );

  final String memberId;
  final int paise;
  final String? note;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'memberId': memberId,
    'paise': paise,
    'note': note,
    'at': at.toUtc().toIso8601String(),
  };
}

class PendingState {
  const PendingState({this.members = const [], this.entries = const []});

  final List<PendingMember> members;
  final List<PendingEntry> entries;

  PendingMember? member(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  int net(String memberId) => entries
      .where((e) => e.memberId == memberId)
      .fold(0, (sum, e) => sum + e.paise);
}

/// Ids of pending members start with this; server ids are UUIDs.
const pendingIdPrefix = 'p-';

/// Reads and writes [PendingState] as JSON in the secure key store.
class PendingStore {
  const PendingStore(this._keys);

  static const _name = 'pending_people';
  final KeyStore _keys;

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
      );
    } on Object {
      // Unreadable or corrupt: start empty rather than block the screen.
      return const PendingState();
    }
  }

  Future<void> write(PendingState state) => _keys.write(
    _name,
    utf8.encode(
      jsonEncode({
        'members': [for (final m in state.members) m.toJson()],
        'entries': [for (final e in state.entries) e.toJson()],
      }),
    ),
  );
}

final pendingStoreProvider = Provider<PendingStore>(
  (ref) => PendingStore(ref.watch(keyStoreProvider)),
);

class PendingNotifier extends AsyncNotifier<PendingState> {
  @override
  Future<PendingState> build() => ref.watch(pendingStoreProvider).read();

  Future<PendingMember> add(String name, String phone) async {
    final current = await future;
    final member = PendingMember(
      id: '$pendingIdPrefix${const Uuid().v4()}',
      name: name.trim(),
      phone: phone.trim(),
    );
    await _save(
      PendingState(
        members: [...current.members, member],
        entries: current.entries,
      ),
    );
    return member;
  }

  /// Adds amounts (and settlements) for pending members in one write.
  Future<void> addEntries(List<PendingEntry> added) async {
    if (added.isEmpty) return;
    final current = await future;
    await _save(
      PendingState(
        members: current.members,
        entries: [...current.entries, ...added],
      ),
    );
  }

  Future<void> _save(PendingState next) async {
    await ref.read(pendingStoreProvider).write(next);
    state = AsyncData(next);
  }
}

final pendingPeopleProvider =
    AsyncNotifierProvider<PendingNotifier, PendingState>(PendingNotifier.new);
