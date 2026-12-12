import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/people_repository.dart'
    show peopleProvider;
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_key_store.dart';

class _ThrowingKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('read');

  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('write');
}

/// Runs [onSnapshotWrite] when the copy is written, like an owner change that
/// lands in the middle of a save.
class _FlippingKeys extends MemoryKeyStore {
  _FlippingKeys(this.onSnapshotWrite);

  final void Function() onSnapshotWrite;

  @override
  Future<void> write(String name, List<int> value) async {
    await super.write(name, value);
    if (name == 'split_snapshot_me' && value.isNotEmpty) onSnapshotWrite();
  }
}

const _flat = Group(id: 'g1', name: 'Flat', memberCount: 2);
const _rohan = Member(userId: 'u2', name: 'Rohan', orbHue: 'cyan');
const _priya = Member(userId: 'u3', name: 'Priya');

SplitSnapshot _snap({
  List<Member> people = const [_rohan],
  Map<String, List<Member>> groupMembers = const {},
}) => SplitSnapshot(
  meId: 'me',
  groups: const [_flat],
  people: people,
  groupMembers: groupMembers,
);

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ProviderContainer _container(
  KeyStore keys, {
  Future<String> Function()? owner,
  Future<String> Function()? me,
  Future<List<Group>> Function()? groups,
  Future<List<Member>> Function()? people,
}) {
  final List<Override> overrides = [
    keyStoreProvider.overrideWithValue(keys),
    pendingOwnerProvider.overrideWith((ref) => (owner ?? () async => 'me')()),
    meIdProvider.overrideWith((ref) => (me ?? () async => 'me')()),
    groupsProvider.overrideWith(
      (ref) => (groups ?? () async => const [_flat])(),
    ),
    peopleProvider.overrideWith(
      (ref) =>
          (people ??
          () async => const [
            Member(userId: 'u2', name: 'Rohan', orbHue: 'cyan'),
          ])(),
    ),
  ];
  final c = ProviderContainer(overrides: overrides);
  addTearDown(c.dispose);
  c.listen(splitDataProvider, (_, _) {});
  return c;
}

void main() {
  group('SplitSnapshotStore', () {
    test('round trip', () async {
      final keys = MemoryKeyStore();
      final store = SplitSnapshotStore(keys, 'me');
      await store.write(
        _snap(
          groupMembers: {
            'g1': [_rohan, _priya],
          },
        ),
      );
      final back = (await store.read())!;
      expect(back.meId, 'me');
      expect(back.groups.single.name, 'Flat');
      expect(back.groups.single.memberCount, 2);
      expect(back.people.single.orbHue, 'cyan');
      expect(back.groupMembers['g1']!.map((m) => m.name), ['Rohan', 'Priya']);
      expect(back.groupMembers['g1']!.last.orbHue, isNull);
    });

    test('nothing, empty and corrupt bytes read as null', () async {
      final keys = MemoryKeyStore();
      final store = SplitSnapshotStore(keys, 'me');
      expect(await store.read(), isNull);
      keys.values['split_snapshot_me'] = const [];
      expect(await store.read(), isNull);
      keys.values['split_snapshot_me'] = utf8.encode('{not json');
      expect(await store.read(), isNull);
    });

    test('caps people at 200 and groups at 50 on write', () async {
      final store = SplitSnapshotStore(MemoryKeyStore(), 'me');
      await store.write(
        SplitSnapshot(
          meId: 'me',
          groups: [
            for (var i = 0; i < 60; i++)
              Group(id: 'g$i', name: 'G$i', memberCount: 1),
          ],
          people: [
            for (var i = 0; i < 250; i++) Member(userId: 'u$i', name: 'P$i'),
          ],
          groupMembers: {
            'g0': [
              for (var i = 0; i < 250; i++) Member(userId: 'u$i', name: 'P$i'),
            ],
            'g59': const [_rohan],
          },
        ),
      );
      final back = (await store.read())!;
      expect(back.people, hasLength(200));
      expect(back.groups, hasLength(50));
      expect(back.groupMembers['g0'], hasLength(200));
      expect(back.groupMembers.containsKey('g59'), isFalse);
    });

    test('holds no balance and no phone', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'me').write(_snap());
      final text = utf8.decode(keys.values['split_snapshot_me']!);
      expect(text, isNot(contains('netPaise')));
      expect(text, isNot(contains('phone')));
    });

    test('wipeSplitSnapshots empties every indexed key', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'a').write(_snap());
      await SplitSnapshotStore(keys, 'b').write(_snap());
      await SplitSnapshotStore(keys, 'b').write(_snap());
      await wipeSplitSnapshots(keys);
      expect(keys.values['split_snapshot_a'], isEmpty);
      expect(keys.values['split_snapshot_b'], isEmpty);
      expect(keys.values['split_snapshot_index'], isEmpty);
      expect(await SplitSnapshotStore(keys, 'a').read(), isNull);
      // Nothing indexed, and a store that fails: both are fine.
      await wipeSplitSnapshots(keys);
      await wipeSplitSnapshots(_ThrowingKeys());
    });
  });

  group('splitDataProvider', () {
    test('fresh values are saved as the copy', () async {
      final keys = MemoryKeyStore();
      final c = _container(keys);
      await _settle();
      final data = c.read(splitDataProvider).requireValue;
      expect(data.fresh, isTrue);
      expect(data.meId, 'me');
      expect(data.people.single.name, 'Rohan');
      final saved = (await SplitSnapshotStore(keys, 'me').read())!;
      expect(saved.people.single.userId, 'u2');
      expect(saved.groups.single.id, 'g1');
      expect(
        utf8.decode(keys.values['split_snapshot_me']!),
        isNot(contains('500')),
      );
    });

    test('a hanging network draws the copy, not fresh', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'me').write(_snap());
      final never = Completer<Never>();
      final c = _container(
        keys,
        me: () => never.future,
        groups: () => never.future,
        people: () => never.future,
      );
      await _settle();
      final data = c.read(splitDataProvider).requireValue;
      expect(data.fresh, isFalse);
      expect(data.error, isNull);
      expect(data.people.single.name, 'Rohan');
    });

    test('no copy and a hanging network is loading', () async {
      final never = Completer<Never>();
      final c = _container(
        MemoryKeyStore(),
        me: () => never.future,
        groups: () => never.future,
        people: () => never.future,
      );
      await _settle();
      expect(c.read(splitDataProvider).isLoading, isTrue);
    });

    test('a failed refresh keeps the copy and carries the error', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'me').write(_snap());
      final c = _container(keys, groups: () async => throw StateError('down'));
      await _settle();
      final data = c.read(splitDataProvider).requireValue;
      expect(data.fresh, isFalse);
      expect(data.error, isA<StateError>());
      expect(data.meId, 'me');
    });

    test('a failure with no copy is device-only data with the error', () async {
      final c = _container(
        MemoryKeyStore(),
        people: () async => throw StateError('down'),
      );
      await _settle();
      final data = c.read(splitDataProvider).requireValue;
      expect(data.meId, isNull);
      expect(data.people, isEmpty);
      expect(data.error, isA<StateError>());
    });

    test(
      'fresh values keep known group members of groups that remain',
      () async {
        final keys = MemoryKeyStore();
        await SplitSnapshotStore(keys, 'me').write(
          _snap(
            groupMembers: {
              'g1': [_rohan, _priya],
              'gone': const [_priya],
            },
          ),
        );
        final c = _container(keys);
        await _settle();
        final data = c.read(splitDataProvider).requireValue;
        expect(data.fresh, isTrue);
        expect(data.groupMembers.keys, ['g1']);
        final saved = (await SplitSnapshotStore(keys, 'me').read())!;
        expect(saved.groupMembers.keys, ['g1']);
      },
    );

    test('an unreadable key store still draws fresh values', () async {
      final c = _container(_ThrowingKeys());
      await _settle();
      expect(c.read(splitDataProvider).requireValue.fresh, isTrue);
    });
  });

  group('SplitSnapshotNotifier', () {
    test('rememberGroup adds members, once, for a listed group', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'me').write(_snap());
      final never = Completer<Never>();
      final c = _container(
        keys,
        me: () => never.future,
        groups: () => never.future,
        people: () => never.future,
      );
      final notifier = c.read(splitSnapshotProvider.notifier);
      await notifier.rememberGroup('g1', [_rohan, _priya]);
      expect(
        (await SplitSnapshotStore(keys, 'me').read())!.groupMembers['g1'],
        hasLength(2),
      );
      expect(
        c.read(splitSnapshotProvider).value!.groupMembers['g1'],
        hasLength(2),
      );
      // The same members again changes nothing.
      keys.values.remove('split_snapshot_me');
      await notifier.rememberGroup('g1', [_rohan, _priya]);
      expect(keys.values.containsKey('split_snapshot_me'), isFalse);
      // A group the copy does not list is not added.
      await notifier.rememberGroup('other', [_rohan]);
      expect(keys.values.containsKey('split_snapshot_me'), isFalse);
    });

    test('rememberGroup without a copy does nothing', () async {
      final keys = MemoryKeyStore();
      final never = Completer<Never>();
      final c = _container(
        keys,
        me: () => never.future,
        groups: () => never.future,
        people: () => never.future,
      );
      await c.read(splitSnapshotProvider.notifier).rememberGroup('g1', [
        _rohan,
      ]);
      expect(keys.values, isEmpty);
    });
  });

  group('owner safety', () {
    test('a copy saved for A is not read for B', () async {
      final keys = MemoryKeyStore();
      await SplitSnapshotStore(keys, 'a').write(_snap());
      final never = Completer<Never>();
      final c = _container(
        keys,
        owner: () async => 'b',
        me: () => never.future,
        groups: () => never.future,
        people: () => never.future,
      );
      expect(await c.read(splitSnapshotProvider.future), isNull);
    });

    test('a save for another user writes nothing', () async {
      final keys = MemoryKeyStore();
      final c = _container(keys, owner: () async => 'b');
      await _settle();
      // Fresh values arrive for user "me" while the phone's owner is "b".
      expect(
        keys.values.keys.where((k) => k.startsWith('split_snapshot')),
        isEmpty,
      );
      await c.read(splitSnapshotProvider.notifier).save(_snap());
      expect(
        keys.values.keys.where((k) => k.startsWith('split_snapshot')),
        isEmpty,
      );
    });

    test('a save that races an owner change takes its write back', () async {
      late ProviderContainer c;
      var owner = 'me';
      final keys = _FlippingKeys(() {
        owner = 'other';
        c.invalidate(pendingOwnerProvider);
      });
      c = _container(
        keys,
        owner: () async => owner,
        me: () => Completer<String>().future,
      );
      await c.read(splitSnapshotProvider.future);
      await c.read(splitSnapshotProvider.notifier).save(_snap());
      expect(keys.values['split_snapshot_me'], isEmpty);
    });

    test('rememberGroup with no owner does not throw', () async {
      final c = _container(
        MemoryKeyStore(),
        owner: () async => throw StateError('no owner'),
      );
      await c.read(splitSnapshotProvider.notifier).rememberGroup('g1', [
        _rohan,
      ]);
    });

    test(
      'a failed refresh after fresh values carries no stale error',
      () async {
        var calls = 0;
        final c = _container(
          MemoryKeyStore(),
          groups: () async =>
              ++calls == 1 ? const [_flat] : throw StateError('down'),
        );
        await _settle();
        c.invalidate(groupsProvider);
        await _settle();
        final data = c.read(splitDataProvider).requireValue;
        expect(data.fresh, isTrue);
        expect(data.error, isNull);
      },
    );
  });
}
