import 'dart:io';
import 'dart:typed_data';

import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/features/splits/files_repository.dart';
import 'package:fincy/features/splits/people_repository.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_api.dart';
import '../../support/splits_harness.dart';

const _member = {'userId': rohanId, 'name': 'Rohan', 'orbHue': 'cyan'};

Map<String, Object?> _invite({String? groupId = flatId}) => {
  'id': 'inv1',
  'groupId': groupId,
  'groupName': groupId == null ? null : 'Flat 302',
  'groupPhotoFileId': null,
  'inviter': {'userId': meId, 'name': 'Me', 'orbHue': 'azure'},
  'invitee': _member,
  'status': 'pending',
  'createdAt': '2026-12-12T10:00:00.000Z',
};

Map<String, Object?> _detail() => {
  ...groupDetail(),
  'photoFileId': 'f1',
  'pendingInvites': [
    {'inviteId': 'i1', 'userId': priyaId, 'name': 'Priya', 'orbHue': null},
  ],
  'nextBefore': 'cur',
};

SeenRequest _last(FakeApi api) => api.requests.last;

SplitsRepository _repo(FakeApi api) =>
    SplitsRepository(ApiHarness(api, session: oldSession).client);

PeopleRepository _people(FakeApi api) =>
    PeopleRepository(ApiHarness(api, session: oldSession).client);

void main() {
  group('models', () {
    test('Expense parses the new fields', () {
      final e = Expense.fromJson(splitSaved.json! as Map<String, Object?>);
      expect(e.occurredOn, DateTime(2026, 12, 12));
      expect(e.deleted, isFalse);
      expect(e.fileIds, isEmpty);
      expect(e.groupId, isNull);
      final full = Expense.fromJson({
        ...expense(),
        'updatedBy': rohanId,
        'occurredOn': '2026-12-01',
        'deleted': true,
        'deletedBy': meId,
        'fileIds': ['a', 'b'],
      });
      expect(full.groupId, flatId);
      expect(full.updatedBy, rohanId);
      expect(full.occurredOn, DateTime.parse('2026-12-01'));
      expect(full.deleted, isTrue);
      expect(full.deletedBy, meId);
      expect(full.fileIds, ['a', 'b']);
    });

    test('an older answer defaults the new fields', () {
      final e = Expense.fromJson(expense());
      expect(e.occurredOn, DateTime(2026, 12, 5));
      expect(e.deleted, isFalse);
      expect(e.fileIds, isEmpty);
      expect(e.updatedBy, isNull);
      final detail = GroupDetail.fromJson(groupDetail());
      expect(detail.photoFileId, isNull);
      expect(detail.pendingInvites, isEmpty);
      expect(detail.nextBefore, isNull);
      expect(
        Group.fromJson({'id': 'g', 'name': 'G', 'memberCount': 1}).photoFileId,
        isNull,
      );
    });

    test('GroupDetail parses photo, pending invites and cursor', () {
      final d = GroupDetail.fromJson(_detail());
      expect(d.photoFileId, 'f1');
      expect(d.pendingInvites.single.inviteId, 'i1');
      expect(d.pendingInvites.single.name, 'Priya');
      expect(d.nextBefore, 'cur');
    });

    test('lookup answers parse into the sealed type', () {
      final on = PersonLookup.fromJson({'onFincy': true, ..._member});
      expect((on as OnFincy).member.userId, rohanId);
      expect(PersonLookup.fromJson({'onFincy': false}), isA<NotOnFincy>());
      expect(
        PersonLookup.fromJson({'onFincy': false, 'self': true}),
        isA<SelfLookup>(),
      );
    });
  });

  group('SplitsRepository', () {
    test('createSplit sends date and photos and returns the split', () async {
      final api = splitsApi()..on('POST', '/v1/splits', (_) => splitSaved);
      final outcome = await _repo(api).createSplit(
        SplitRequest(
          groupId: null,
          paise: 1000,
          note: null,
          payerUserId: meId,
          shares: const [Share(userId: meId, paise: 1000)],
          occurredOn: DateTime(2026, 12, 3),
          fileIds: const ['f1'],
          ticket: 't',
        ),
      );
      expect((outcome as SplitSaved).expense.id, 'e-new');
      expect(_last(api).body, {
        'paise': 1000,
        'payerUserId': meId,
        'shares': [
          {'userId': meId, 'paise': 1000},
        ],
        'occurredOn': '2026-12-03',
        'fileIds': ['f1'],
        'ticket': 't',
        'waited': true,
      });
    });

    test('expense gets one split', () async {
      final api = splitsApi()
        ..on('GET', '/v1/splits/e1', (_) => FakeReply(200, expense()));
      expect((await _repo(api).expense('e1')).id, 'e1');
    });

    test('a photo edit keeps what someone else did to the photos', () async {
      // Since the form opened the other person added f4 and removed f2.
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits/e1',
          (_) => FakeReply(200, {
            ...expense(),
            'fileIds': ['f1', 'f4'],
          }),
        )
        ..on('PATCH', '/v1/splits/e1', (_) => FakeReply(200, expense()));
      final from = Expense.fromJson({
        ...expense(),
        'fileIds': ['f1', 'f2', 'f3'],
      });
      await _repo(api).updateSplit(
        from,
        SplitRequest(
          groupId: flatId,
          paise: from.paise,
          note: from.note,
          payerUserId: from.payerUserId,
          shares: from.shares,
          // This user removed f3 and added f5.
          fileIds: const ['f1', 'f2', 'f5'],
        ),
      );
      expect((_last(api).body! as Map)['fileIds'], ['f1', 'f4', 'f5']);
    });

    test('updateSplit sends only what changed', () async {
      final api = splitsApi()
        ..on('PATCH', '/v1/splits/e1', (_) => FakeReply(200, expense()));
      api.on('GET', '/v1/splits/e1', (_) => FakeReply(200, expense()));
      final from = Expense.fromJson(expense(paise: 1000));
      SplitRequest request({
        int paise = 1000,
        String? note = 'BESCOM electricity',
        String payer = meId,
        List<Share>? shares,
        DateTime? on,
        List<String> files = const [],
      }) => SplitRequest(
        groupId: flatId,
        paise: paise,
        note: note,
        payerUserId: payer,
        shares:
            shares ??
            const [
              Share(userId: meId, paise: 500),
              Share(userId: rohanId, paise: 500),
            ],
        ticket: 'tk',
        occurredOn: on ?? from.occurredOn,
        fileIds: files,
      );
      Future<Object?> patch(SplitRequest r) async {
        await _repo(api).updateSplit(from, r);
        expect(_last(api).method, 'PATCH');
        return _last(api).body;
      }

      // Nothing changed: no request at all, the split comes back as it was.
      final calls = api.requests.length;
      expect(await _repo(api).updateSplit(from, request()), same(from));
      expect(api.requests.length, calls);
      expect(await patch(request(note: 'New')), {'note': 'New'});
      expect(await patch(request(note: '')), {'note': null});
      expect(await patch(request(payer: rohanId)), {'payerUserId': rohanId});
      expect(await patch(request(files: ['f1'])), {
        'fileIds': ['f1'],
      });
      expect(await patch(request(on: DateTime(2026, 12, 3))), {
        'occurredOn': '2026-12-03',
      });
      final money = {
        'paise': 1200,
        'shares': [
          {'userId': meId, 'paise': 700},
          {'userId': rohanId, 'paise': 500},
        ],
      };
      expect(
        await patch(
          request(
            paise: 1200,
            shares: const [
              Share(userId: meId, paise: 700),
              Share(userId: rohanId, paise: 500),
            ],
          ),
        ),
        money,
      );
      // Same amount, different people: the shares go with the amount.
      expect(
        await patch(
          request(
            shares: const [
              Share(userId: meId, paise: 500),
              Share(userId: priyaId, paise: 500),
            ],
          ),
        ),
        {
          'paise': 1000,
          'shares': [
            {'userId': meId, 'paise': 500},
            {'userId': priyaId, 'paise': 500},
          ],
        },
      );
      // One person fewer is a change too.
      expect(
        (await patch(
              request(shares: const [Share(userId: meId, paise: 1000)]),
            ))!
            as Map,
        contains('shares'),
      );
    });

    test('deleteSplit deletes', () async {
      final api = splitsApi()
        ..on('DELETE', '/v1/splits/e1', (_) => const FakeReply(204));
      await _repo(api).deleteSplit('e1');
      expect(_last(api).method, 'DELETE');
    });

    test('expenses pages by group or person', () async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits',
          (_) => FakeReply(200, {
            'items': [expense()],
            'nextBefore': 'cur',
          }),
        );
      final page = await _repo(
        api,
      ).expenses(groupId: flatId, before: 'b', limit: 5);
      expect(page.items.single.id, 'e1');
      expect(page.nextBefore, 'cur');
      await _repo(api).expenses(withUserId: rohanId);
      expect(api.count('GET', '/v1/splits'), 2);
    });

    test('summary reads the month', () async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/balances/summary',
          (_) => const FakeReply(200, {
            'owedToYouPaise': 1,
            'youOwePaise': 2,
            'lentThisMonthPaise': 3,
            'borrowedThisMonthPaise': 4,
          }),
        );
      final s = await _repo(api).summary(DateTime(2026, 3));
      expect(
        [s.owedToYou, s.youOwe, s.lentThisMonth, s.borrowedThisMonth],
        [1, 2, 3, 4],
      );
    });

    test('breakdown reads people with group and one-to-one parts', () async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/balances/breakdown',
          (_) => const FakeReply(200, [
            {
              'userId': rohanId,
              'name': 'Rohan',
              'orbHue': 'cyan',
              'netPaise': 44000,
              'parts': [
                {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': 56000},
                {'groupId': null, 'groupName': null, 'netPaise': -12000},
              ],
            },
            {
              'userId': priyaId,
              'name': 'Priya',
              'orbHue': null,
              'netPaise': -500,
              'parts': <Object?>[],
            },
          ]),
        );
      final list = await _repo(api).breakdown();
      expect(list.map((b) => b.name), ['Rohan', 'Priya']);
      expect(list[0].orbHue, 'cyan');
      expect(list[0].netPaise, 44000);
      expect(list[0].parts[0].groupId, flatId);
      expect(list[0].parts[0].groupName, 'Flat 302');
      expect(list[0].parts[1].groupId, isNull);
      expect(list[0].parts[1].groupName, isNull);
      expect(list[0].parts[1].netPaise, -12000);
      expect(list[1].orbHue, isNull);
      expect(list[1].parts, isEmpty);
    });

    test('balanceBreakdownProvider loads the breakdown', () async {
      final api = splitsApi()
        ..on('GET', '/v1/balances/breakdown', (_) => const FakeReply(200, []));
      final container = ProviderContainer(
        overrides: [splitsRepositoryProvider.overrideWithValue(_repo(api))],
      );
      addTearDown(container.dispose);
      expect(await container.read(balanceBreakdownProvider.future), isEmpty);
      expect(api.count('GET', '/v1/balances/breakdown'), 1);
    });

    test('group edits patch name and photo', () async {
      final api = splitsApi()
        ..on('PATCH', '/v1/groups/g1', (_) => FakeReply(200, _detail()));
      final repo = _repo(api);
      await repo.renameGroup('g1', 'Goa');
      expect(_last(api).body, {'name': 'Goa'});
      final d = await repo.setGroupPhoto('g1', null);
      expect(_last(api).body, {'photoFileId': null});
      expect(d.photoFileId, 'f1');
      await repo.setGroupPhoto('g1', 'f2');
      expect(_last(api).body, {'photoFileId': 'f2'});
    });

    test('createGroup sends the photo when given', () async {
      final api = splitsApi()
        ..on(
          'POST',
          '/v1/groups',
          (_) => const FakeReply(201, {
            'id': 'g1',
            'name': 'Goa',
            'memberCount': 1,
            'photoFileId': 'f1',
          }),
        );
      final g = await _repo(
        api,
      ).createGroup('Goa', [rohanId], clientId: 'c1', photoFileId: 'f1');
      expect(g.photoFileId, 'f1');
      expect(_last(api).body, {
        'name': 'Goa',
        'memberUserIds': [rohanId],
        'photoFileId': 'f1',
        'clientId': 'c1',
      });
    });

    test('removeMember and deleteGroup map 409 balance_not_settled', () async {
      final api = splitsApi()
        ..on(
          'DELETE',
          '/v1/groups/g1/members/$rohanId',
          (_) => const FakeReply(409, {'error': 'balance_not_settled'}),
        )
        ..on(
          'DELETE',
          '/v1/groups/g1',
          (_) => const FakeReply(409, {'error': 'balance_not_settled'}),
        )
        ..on(
          'DELETE',
          '/v1/groups/g2',
          (_) => const FakeReply(403, {'error': 'forbidden'}),
        )
        ..on('DELETE', '/v1/groups/g3', (_) => const FakeReply(204));
      final repo = _repo(api);
      await expectLater(
        repo.removeMember('g1', rohanId),
        throwsA(isA<BalanceNotSettled>()),
      );
      expect(const BalanceNotSettled().toString(), 'BalanceNotSettled');
      await expectLater(
        repo.deleteGroup('g1'),
        throwsA(isA<BalanceNotSettled>()),
      );
      await expectLater(
        repo.deleteGroup('g2'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
      await repo.deleteGroup('g3');
    });
  });

  group('PeopleRepository', () {
    test('lookup posts the phone', () async {
      final api = FakeApi()
        ..on(
          'POST',
          '/v1/people/lookup',
          (_) => const FakeReply(200, {'onFincy': false}),
        );
      expect(await _people(api).lookup('+919800000001'), isA<NotOnFincy>());
      expect(_last(api).body, {'phone': '+919800000001'});
    });

    test('inviteToGroup and its 409 codes', () async {
      final api = FakeApi()
        ..reply('POST', '/v1/groups/g1/invites/users', [
          FakeReply(201, _invite()),
          const FakeReply(409, {'error': 'reinvite_too_soon'}),
          const FakeReply(409, {'error': 'already_member'}),
          const FakeReply(409, {'error': 'group_full'}),
        ]);
      final repo = _people(api);
      final invite = await repo.inviteToGroup('g1', rohanId);
      expect(invite.groupName, 'Flat 302');
      expect(invite.invitee.userId, rohanId);
      expect(_last(api).body, {'userId': rohanId});
      await expectLater(
        repo.inviteToGroup('g1', rohanId),
        throwsA(isA<ReinviteTooSoon>()),
      );
      await expectLater(
        repo.inviteToGroup('g1', rohanId),
        throwsA(isA<AlreadyMember>()),
      );
      expect(const ReinviteTooSoon().toString(), 'ReinviteTooSoon');
      expect(const AlreadyMember().toString(), 'AlreadyMember');
      await expectLater(
        repo.inviteToGroup('g1', rohanId),
        throwsA(isA<ApiException>()),
      );
    });

    test('requestConnection gives an invite, or null when connected', () async {
      final api = FakeApi()
        ..reply('POST', '/v1/connections', [
          FakeReply(201, _invite(groupId: null)),
          const FakeReply(200, {'connected': true}),
        ]);
      final repo = _people(api);
      expect((await repo.requestConnection(rohanId))!.groupId, isNull);
      expect(_last(api).body, {'userId': rohanId});
      expect(await repo.requestConnection(rohanId), isNull);
    });

    test('invites, accept, reject, cancel', () async {
      final api = FakeApi()
        ..on(
          'GET',
          '/v1/invites',
          (_) => FakeReply(200, {
            'incoming': [_invite()],
            'outgoing': <Object?>[],
          }),
        )
        ..on(
          'POST',
          '/v1/invites/inv1/accept',
          (_) => FakeReply(200, _invite()),
        )
        ..on(
          'POST',
          '/v1/invites/inv1/reject',
          (_) => FakeReply(200, _invite()),
        )
        ..on('DELETE', '/v1/invites/inv1', (_) => const FakeReply(204));
      final repo = _people(api);
      final inbox = await repo.invites();
      expect(inbox.incoming.single.status, 'pending');
      expect(inbox.outgoing, isEmpty);
      await repo.accept('inv1');
      await repo.reject('inv1');
      await repo.cancel('inv1');
      expect(api.requests.map((r) => '${r.method} ${r.path}'), [
        'GET /v1/invites',
        'POST /v1/invites/inv1/accept',
        'POST /v1/invites/inv1/reject',
        'DELETE /v1/invites/inv1',
      ]);
    });

    test('push token and split push', () async {
      final api = FakeApi()
        ..on('PUT', '/v1/me/push-token', (_) => const FakeReply(204))
        ..on('DELETE', '/v1/me/push-token', (_) => const FakeReply(204))
        ..on('PATCH', '/v1/me', (_) => const FakeReply(200, {}));
      final repo = _people(api);
      await repo.registerPushToken('d1', 'tok', 'android');
      expect(_last(api).body, {
        'deviceId': 'd1',
        'token': 'tok',
        'platform': 'android',
      });
      await repo.unregisterPushToken('d1');
      expect(_last(api).body, {'deviceId': 'd1'});
      await repo.setSplitPush(false);
      expect(_last(api).body, {'splitPush': false});
    });
  });

  group('FilesRepository', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('fincy_files'));
    tearDown(() => dir.deleteSync(recursive: true));

    final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 1, 2, 3]);
    const id = '00000000-0000-4000-8000-0000000000f1';

    FilesRepository repoWith(MockClient client) => FilesRepository(
      ApiHarness(FakeApi(), session: oldSession, http: client).client,
      cacheDir: () async => dir,
    );

    test('upload posts raw bytes with the kind header', () async {
      late http.Request seen;
      final repo = repoWith(
        MockClient((req) async {
          seen = req;
          return http.Response(
            '{"id":"$id"}',
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      expect(await repo.upload(jpeg, kind: FileKind.splitPhoto), id);
      expect(seen.method, 'POST');
      expect(seen.url.path, '/v1/files');
      expect(seen.headers['x-file-kind'], 'split_photo');
      expect(seen.headers['content-type'], 'image/jpeg');
      expect(seen.bodyBytes, jpeg);
    });

    test('upload tells PNG and WebP from JPEG by their first bytes', () async {
      final types = <String?>[];
      final repo = repoWith(
        MockClient((req) async {
          types.add(req.headers['content-type']);
          return http.Response(
            '{"id":"$id"}',
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final png = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 1, 2]);
      final webp = Uint8List.fromList([
        ...'RIFF'.codeUnits,
        0,
        0,
        0,
        0,
        ...'WEBP'.codeUnits,
      ]);
      final riffOnly = Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, 1]);
      for (final bytes in [png, webp, riffOnly, Uint8List(0)]) {
        await repo.upload(bytes, kind: FileKind.splitPhoto);
      }
      expect(types, ['image/png', 'image/webp', 'image/jpeg', 'image/jpeg']);
    });

    test('bytes is fetched once, then served from memory and disk', () async {
      var gets = 0;
      MockClient client() => MockClient((req) async {
        gets++;
        expect(req.url.path, '/v1/files/$id');
        return http.Response.bytes(
          jpeg,
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      });
      final repo = repoWith(client());
      expect(await repo.bytes(id), jpeg);
      expect(await repo.bytes(id), jpeg);
      expect(gets, 1);
      expect(File('${dir.path}/files/$id').readAsBytesSync(), jpeg);
      // A new repository (app restart) reads the disk copy.
      expect(await repoWith(client()).bytes(id), jpeg);
      expect(gets, 1);
    });

    test('wipePhotoCache removes the cached files', () async {
      final repo = repoWith(
        MockClient((req) async => http.Response.bytes(jpeg, 200)),
      );
      await repo.bytes(id);
      expect(File('${dir.path}/files/$id').existsSync(), isTrue);
      await wipePhotoCache(cacheDir: () async => dir);
      expect(Directory('${dir.path}/files').existsSync(), isFalse);
      // Nothing cached, or no plugin: still fine.
      await wipePhotoCache(cacheDir: () async => dir);
      await wipePhotoCache(cacheDir: () async => throw StateError('no'));
    });

    test('an unreadable or unwritable cache falls back to memory', () async {
      MockClient client() =>
          MockClient((req) async => http.Response.bytes(jpeg, 200));
      // A cached file that cannot be read: fetched again.
      final cached = File('${dir.path}/files/$id')
        ..createSync(recursive: true)
        ..writeAsBytesSync([9]);
      await Process.run('chmod', ['000', cached.path]);
      addTearDown(() => Process.run('chmod', ['600', cached.path]));
      expect(await repoWith(client()).bytes(id), jpeg);
      // A cache dir that cannot be created: still served.
      final blocked = Directory.systemTemp.createTempSync('fincy_blocked');
      addTearDown(() => blocked.deleteSync(recursive: true));
      File('${blocked.path}/files').writeAsStringSync('not a dir');
      final repo = FilesRepository(
        ApiHarness(FakeApi(), session: oldSession, http: client()).client,
        cacheDir: () async => blocked,
      );
      expect(await repo.bytes(id), jpeg);
    });

    test('the provider builds a repository on the app api client', () {
      final container = ProviderContainer(overrides: apiOverrides(FakeApi()));
      addTearDown(container.dispose);
      expect(container.read(filesRepositoryProvider), isA<FilesRepository>());
    });

    test('an odd id never touches the disk, and errors surface', () async {
      final repo = repoWith(
        MockClient(
          (req) async => req.url.path.endsWith('nope')
              ? http.Response('{"error":"not_found"}', 404)
              : http.Response.bytes(jpeg, 200),
        ),
      );
      expect(await repo.bytes('../x'), jpeg);
      expect(Directory('${dir.path}/files').existsSync(), isFalse);
      await expectLater(repo.bytes('nope'), throwsA(isA<ApiException>()));
    });
  });
}
