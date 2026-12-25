import 'dart:convert';

import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/live_inbox.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/split_math.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart' show openMemoryEngine;
import '../../support/splits_harness.dart';

SplitsRepository _repo(FakeApi api) =>
    SplitsRepository(ApiHarness(api, session: oldSession).client);

SplitRequest _request({String? ticket, String? note = 'Dinner'}) =>
    SplitRequest(
      groupId: null,
      paise: 1000,
      note: note,
      payerUserId: meId,
      shares: const [Share(userId: meId, paise: 1000)],
      ticket: ticket,
    );

void main() {
  test('an owed-everything plan follows the amount until edited by hand', () {
    const plan = SplitPlan(type: SplitType.exact, owedBy: 'r');
    final ids = ['me', 'r'];
    expect(plan.rebased(500, ids).inputs, {'me': 0, 'r': 500});
    // A payer change keeps the choice; a new input or type clears it.
    expect(plan.copyWith(payerId: 'r').owedBy, 'r');
    expect(plan.copyWith(inputs: {'me': 1}).owedBy, isNull);
    expect(plan.copyWith(type: SplitType.percent).owedBy, isNull);
    // Not exact, or the person left: the plan stays as it is.
    expect(const SplitPlan(owedBy: 'r').rebased(500, ids).inputs, isEmpty);
    expect(plan.rebased(500, ['me']).inputs, isEmpty);
  });

  group('split math', () {
    test('equal shares sum exactly and give the remainder to the first', () {
      expect(equalShares(1000, 3), [334, 333, 333]);
      expect(equalShares(324000, 4), [81000, 81000, 81000, 81000]);
      expect(equalShares(1, 3), [1, 0, 0]);
      for (final total in [1, 7, 99, 100001]) {
        for (var n = 1; n < 9; n++) {
          expect(equalShares(total, n).fold(0, (a, b) => a + b), total);
        }
      }
    });

    test('parsePaise reads rupees', () {
      expect(parsePaise('1240'), 124000);
      expect(parsePaise(' 1240.5 '), 124050);
      expect(parsePaise('1240.05'), 124005);
      expect(parsePaise('0'), isNull);
      expect(parsePaise(''), isNull);
      expect(parsePaise('12.345'), isNull);
      expect(parsePaise('abc'), isNull);
      expect(parsePaise('-5'), isNull);
    });

    test('paiseToInput round-trips', () {
      expect(paiseToInput(124000), '1240');
      expect(paiseToInput(124005), '1240.05');
      expect(paiseToInput(124050), '1240.50');
      expect(parsePaise(paiseToInput(124050)), 124050);
    });
  });

  group('pending people store', () {
    test('round-trips members, entries and groups', () async {
      final keys = MemoryKeyStore();
      final store = PendingStore(keys, meId);
      expect((await store.read()).members, isEmpty);
      final at = DateTime.utc(2026, 12, 5);
      await store.write(
        PendingState(
          members: const [
            PendingMember(id: 'p-1', name: 'Kabir', phone: '+919800000001'),
            PendingMember(id: 'p-2', name: 'Dev', phone: '+919800000002'),
          ],
          entries: [
            PendingEntry(memberId: 'p-1', paise: 500, note: null, at: at),
            PendingEntry(memberId: 'p-1', paise: -200, note: 'x', at: at),
          ],
          groups: const {
            'g1': ['p-1'],
          },
        ),
      );
      final read = await store.read();
      expect(read.members.first.phone, '+919800000001');
      expect(read.member('p-1')!.name, 'Kabir');
      expect(read.member('nope'), isNull);
      expect(read.net('p-1'), 300);
      expect(read.entries.last.note, 'x');
      expect(read.inGroup('g1').single.name, 'Kabir');
      expect(read.inGroup('other'), isEmpty);
      expect(keys.values.containsKey('pending_people_$meId'), isTrue);
      expect(keys.values.containsKey('pending_people'), isFalse);
    });

    test('an old save without groups still reads', () async {
      final keys = MemoryKeyStore()
        ..values['pending_people_$meId'] = utf8.encode(
          jsonEncode({'members': <Object>[], 'entries': <Object>[]}),
        );
      expect((await PendingStore(keys, meId).read()).groups, isEmpty);
    });

    test('each user has their own people', () async {
      final keys = MemoryKeyStore();
      await PendingStore(keys, meId).write(
        const PendingState(
          members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
        ),
      );
      expect((await PendingStore(keys, priyaId).read()).members, isEmpty);
      expect((await PendingStore(keys, meId).read()).members, hasLength(1));
    });

    test('wipeAll erases every user and lists each key once', () async {
      final keys = MemoryKeyStore();
      const one = PendingState(
        members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
      );
      await PendingStore(keys, meId).write(one);
      await PendingStore(keys, meId).write(one);
      await PendingStore(keys, priyaId).write(one);
      expect(
        jsonDecode(utf8.decode(keys.values['pending_people_index']!)),
        hasLength(2),
      );
      await wipePendingPeople(keys);
      expect((await PendingStore(keys, meId).read()).members, isEmpty);
      expect((await PendingStore(keys, priyaId).read()).members, isEmpty);
      // A second wipe, with the index now empty, is harmless.
      await wipePendingPeople(keys);
      await wipePendingPeople(MemoryKeyStore());
    });

    test('wipeAll survives a broken store', () async {
      await wipePendingPeople(_ThrowingKeys());
      final keys = MemoryKeyStore()
        ..values['pending_people_index'] = utf8.encode('not json');
      await wipePendingPeople(keys);
    });

    test('corrupt or unreadable storage reads as empty', () async {
      final keys = MemoryKeyStore()..values['pending_people_$meId'] = [1, 2, 3];
      expect((await PendingStore(keys, meId).read()).members, isEmpty);
      expect(
        (await PendingStore(_ThrowingKeys(), meId).read()).members,
        isEmpty,
      );
    });

    test('notifier adds a member, entries and group, per user', () async {
      final keys = MemoryKeyStore();
      final container = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          meIdProvider.overrideWith((ref) => meId),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(pendingPeopleProvider.notifier);
      final member = await notifier.add(' Kabir ', ' 98000 ');
      expect(member.id, startsWith(pendingIdPrefix));
      expect(member.name, 'Kabir');
      expect(member.phone, '98000');
      await notifier.addEntries(const []);
      await notifier.addToGroup('g1', const []);
      await notifier.addEntries([
        PendingEntry(
          memberId: member.id,
          paise: 810,
          note: null,
          at: DateTime.utc(2026, 12, 5),
        ),
      ]);
      await notifier.addToGroup('g1', [member.id]);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect((saved as Map)['entries'], hasLength(1));
      expect(saved['groups'], {
        'g1': [member.id],
      });
      final state = container.read(pendingPeopleProvider).value!;
      expect(state.net(member.id), 810);
      expect(state.inGroup('g1'), hasLength(1));
    });
  });

  test('a few paise left with someone on this phone is nothing owed', () {
    PendingState state(List<int> amounts) => PendingState(
      entries: [
        for (final paise in amounts)
          PendingEntry(
            memberId: 'p-1',
            paise: paise,
            note: null,
            at: DateTime.utc(2026, 12, 5),
          ),
      ],
    );
    expect(state([10033, -10000]).net('p-1'), 0);
    expect(state([10050, -10000]).net('p-1'), 50);
  });

  group('pending people across engines', () {
    PendingEntry entry(String memberId, int paise) => PendingEntry(
      memberId: memberId,
      paise: paise,
      note: null,
      at: DateTime.utc(2026, 12, 5),
    );

    ProviderContainer open(
      MemoryKeyStore keys, {
      List<Override> more = const [],
    }) {
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          meIdProvider.overrideWith((ref) => meId),
          ...more,
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test(
      'a write re-reads the store, so another engine\'s people are kept',
      () async {
        final keys = MemoryKeyStore();
        final c = open(keys);
        final notifier = c.read(pendingPeopleProvider.notifier);
        final mine = await notifier.add('Kabir', '');
        // The popup engine adds an entry to the same store meanwhile.
        final store = PendingStore(keys, meId);
        final seen = await store.read();
        await store.write(
          PendingState(members: seen.members, entries: [entry(mine.id, 500)]),
        );
        await notifier.addEntries([entry(mine.id, 300)]);
        final saved = await store.read();
        expect(saved.entries.map((e) => e.paise), [500, 300]);
      },
    );

    test('ledgerChanged makes the open state read the store again', () async {
      final keys = MemoryKeyStore();
      final engine = await openMemoryEngine();
      addTearDown(engine.close);
      final c = open(keys, more: [engineProvider.overrideWithValue(engine)]);
      final notifier = c.read(pendingPeopleProvider.notifier);
      final mine = await notifier.add('Kabir', '');
      final store = PendingStore(keys, meId);
      await store.write(
        PendingState(
          members: (await store.read()).members,
          entries: [entry(mine.id, 500)],
        ),
      );
      expect((await c.read(pendingPeopleProvider.future)).entries, isEmpty);
      c.read(liveInboxProvider).ledgerChanged();
      expect(
        (await c.read(pendingPeopleProvider.future)).entries,
        hasLength(1),
      );
    });
  });

  group('repository', () {
    test('parses groups, group detail, balances and the user', () async {
      final repo = _repo(splitsApi());
      expect(await repo.meId(), meId);
      final groups = await repo.groups();
      expect(groups.single.name, 'Flat 302');
      expect(groups.single.memberCount, 3);
      final detail = await repo.group(flatId);
      expect(detail.members, hasLength(3));
      expect(detail.expenses.single.shares, hasLength(2));
      expect(detail.expenses.single.note, 'BESCOM electricity');
      expect(detail.net, 162000);
      final balances = await repo.balances();
      expect(balances.map((b) => b.netPaise), [124000, -35000]);
    });

    test(
      'createSplit sends the body, with ticket and waited when given',
      () async {
        final api = splitsApi()..on('POST', '/v1/splits', (_) => splitSaved);
        final repo = _repo(api);
        expect(await repo.createSplit(_request()), isA<SplitSaved>());
        expect(
          await repo.createSplit(_request(ticket: 't1', note: '')),
          isA<SplitSaved>(),
        );
        expect(api.requests.where((r) => r.path == '/v1/splits').first.body, {
          'paise': 1000,
          'note': 'Dinner',
          'payerUserId': meId,
          'shares': [
            {'userId': meId, 'paise': 1000},
          ],
        });
        expect(api.requests.last.body, {
          'paise': 1000,
          'payerUserId': meId,
          'shares': [
            {'userId': meId, 'paise': 1000},
          ],
          'ticket': 't1',
          'waited': true,
        });
      },
    );

    test('createSplit maps 409 and 402, and rethrows the rest', () async {
      final api = FakeApi()
        ..reply('POST', '/v1/splits', const [
          FakeReply(409, {'error': 'countdown_required'}),
          FakeReply(402, {'error': 'split_limit'}),
          FakeReply(409, {'error': 'other'}),
          FakeReply(500, {'error': 'boom'}),
        ]);
      final repo = _repo(api);
      expect(await repo.createSplit(_request()), isA<SplitNeedsCountdown>());
      expect(await repo.createSplit(_request()), isA<SplitLimitReached>());
      await expectLater(
        repo.createSplit(_request()),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        repo.createSplit(_request()),
        throwsA(isA<ApiException>()),
      );
    });

    test('createGroup posts the name and Fincy members', () async {
      final api = FakeApi()
        ..on(
          'POST',
          '/v1/groups',
          (r) => FakeReply(201, {
            'id': 'g9',
            'name': (r.body! as Map)['name'],
            'createdAt': '2026-12-01T00:00:00.000Z',
            'memberCount': 2,
          }),
        );
      final group = await _repo(
        api,
      ).createGroup('Goa', [rohanId], clientId: 'c1');
      expect(group.id, 'g9');
      expect(api.requests.single.body, {
        'name': 'Goa',
        'memberUserIds': [rohanId],
        'clientId': 'c1',
      });
    });

    test('ticket and settle', () async {
      final api = FakeApi()
        ..on(
          'POST',
          '/v1/splits/ticket',
          (_) => const FakeReply(200, {'ticket': 'abc'}),
        )
        ..on(
          'POST',
          '/v1/settlements',
          (_) => FakeReply(201, settlementJson()),
        );
      final repo = _repo(api);
      expect(await repo.ticket(), 'abc');
      await repo.settle(withUserId: rohanId, paise: 500, paid: true);
      await repo.settle(
        withUserId: rohanId,
        paise: 700,
        paid: false,
        groupId: flatId,
      );
      final bodies = api.requests
          .where((r) => r.path == '/v1/settlements')
          .map((r) => r.body)
          .toList();
      expect(bodies[0], {
        'withUserId': rohanId,
        'paise': 500,
        'direction': 'paid',
      });
      expect(bodies[1], {
        'withUserId': rohanId,
        'paise': 700,
        'direction': 'received',
        'groupId': flatId,
      });
    });
  });
}

class _ThrowingKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('keystore');

  @override
  Future<void> write(String name, List<int> value) => throw StateError('x');
}
