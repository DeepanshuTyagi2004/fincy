import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/key_store.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'fake_api.dart';
import 'memory_key_store.dart';

const meId = '00000000-0000-4000-8000-000000000001';
const rohanId = '00000000-0000-4000-8000-000000000002';
const priyaId = '00000000-0000-4000-8000-000000000003';
const flatId = '00000000-0000-4000-8000-0000000000a1';

Map<String, Object?> balance(String id, String name, int net, [String? hue]) =>
    {'userId': id, 'name': name, 'orbHue': hue ?? 'cyan', 'netPaise': net};

Map<String, Object?> expense({
  String id = 'e1',
  int paise = 324000,
  String? note = 'BESCOM electricity',
  String payer = meId,
}) => {
  'id': id,
  'groupId': flatId,
  'paise': paise,
  'note': note,
  'payerUserId': payer,
  'createdBy': payer,
  'shares': [
    {'userId': meId, 'paise': paise ~/ 2},
    {'userId': rohanId, 'paise': paise - paise ~/ 2},
  ],
  'createdAt': '2026-12-05T10:35:00.000Z',
};

/// A settle-up as the server sends it. By default the user ([meId]) received
/// it from Rohan; [paid] flips it. [party] false makes the user an onlooker
/// (no `withUserId`, no `direction`).
Map<String, Object?> settlementJson({
  String id = 'st1',
  int paise = 124000,
  bool paid = false,
  bool party = true,
  String from = priyaId,
  String to = rohanId,
  String? groupId,
  String? note,
  String occurredOn = '2026-12-12',
  bool deleted = false,
}) => {
  'id': id,
  'groupId': groupId,
  'fromUserId': party ? (paid ? meId : rohanId) : from,
  'toUserId': party ? (paid ? rohanId : meId) : to,
  'withUserId': party ? rohanId : null,
  'direction': party ? (paid ? 'paid' : 'received') : null,
  'paise': paise,
  'occurredOn': occurredOn,
  'note': note,
  'createdBy': party ? meId : from,
  'createdAt': '2026-12-12T10:00:00.000Z',
  'deleted': deleted,
};

Map<String, Object?> groupDetail({List<Object?>? expenses}) => {
  'id': flatId,
  'name': 'Flat 302',
  'createdAt': '2026-12-01T00:00:00.000Z',
  'members': [
    {'userId': meId, 'name': 'Aarav', 'orbHue': 'violet'},
    {'userId': rohanId, 'name': 'Rohan Mehta', 'orbHue': 'cyan'},
    {'userId': priyaId, 'name': 'Priya Nair', 'orbHue': 'azure'},
  ],
  'expenses': expenses ?? [expense()],
  'balances': [
    balance(rohanId, 'Rohan Mehta', 124000),
    balance(priyaId, 'Priya Nair', 38000),
  ],
};

/// A backend with the user, one group, two balances.
FakeApi splitsApi({
  List<Object?>? balances,
  List<Object?>? groups,
  Object? detail,
  List<Object?>? people,
  List<Object?>? breakdown,
}) => FakeApi()
  ..on('GET', '/v1/me', (_) => const FakeReply(200, {'id': meId}))
  ..on(
    'GET',
    '/v1/groups',
    (_) => FakeReply(
      200,
      groups ??
          [
            {
              'id': flatId,
              'name': 'Flat 302',
              'createdAt': '2026-12-01T00:00:00.000Z',
              'memberCount': 3,
            },
          ],
    ),
  )
  ..on(
    'GET',
    '/v1/groups/$flatId',
    (_) => FakeReply(200, detail ?? groupDetail()),
  )
  ..on(
    'GET',
    '/v1/balances',
    (_) => FakeReply(
      200,
      balances ??
          [
            balance(rohanId, 'Rohan Mehta', 124000),
            balance(priyaId, 'Priya Nair', -35000, 'azure'),
          ],
    ),
  )
  // The Overview rows: by default one one-to-one part per balance.
  ..on(
    'GET',
    '/v1/balances/breakdown',
    (_) => FakeReply(200, [
      for (final b
          in breakdown ??
              balances ??
              [
                balance(rohanId, 'Rohan Mehta', 124000),
                balance(priyaId, 'Priya Nair', -35000, 'azure'),
              ])
        (b! as Map<String, Object?>).containsKey('parts')
            ? b
            : {
                ...(b as Map<String, Object?>),
                'parts': [
                  {
                    'groupId': null,
                    'groupName': null,
                    'netPaise': b['netPaise'],
                  },
                ],
              },
    ]),
  )
  // Everyone the user can split with: by default the people with a balance.
  ..on(
    'GET',
    '/v1/people',
    (_) => FakeReply(
      200,
      people ??
          [
            for (final b
                in balances ??
                    [
                      balance(rohanId, 'Rohan Mehta', 124000),
                      balance(priyaId, 'Priya Nair', -35000, 'azure'),
                    ])
              {
                'userId': (b! as Map)['userId'],
                'name': (b as Map)['name'],
                'orbHue': b['orbHue'],
              },
          ],
    ),
  )
  // No settle-ups unless a test says otherwise.
  ..on(
    'GET',
    '/v1/settlements',
    (_) => const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
  )
  // The month totals the header and Home chip read, from the same balances.
  ..on('GET', '/v1/balances/summary', (_) {
    final nets = [
      for (final b
          in balances ??
              [balance(rohanId, 'R', 124000), balance(priyaId, 'P', -35000)])
        (b! as Map)['netPaise']! as int,
    ];
    return FakeReply(200, {
      'owedToYouPaise': nets.where((n) => n > 0).fold(0, (a, n) => a + n),
      'youOwePaise': nets.where((n) => n < 0).fold(0, (a, n) => a - n),
      'lentThisMonthPaise': 0,
      'borrowedThisMonthPaise': 0,
    });
  });

/// Provider overrides that point the app at [api].
List<Override> apiOverrides(FakeApi api, {KeyStore? keys}) => [
  apiClientProvider.overrideWithValue(
    ApiHarness(api, session: oldSession, keys: keys ?? MemoryKeyStore()).client,
  ),
];

/// What `POST /v1/splits` answers (the new split).
const splitSaved = FakeReply(201, {
  'id': 'e-new',
  'groupId': null,
  'paise': 1000,
  'note': null,
  'payerUserId': meId,
  'createdBy': meId,
  'updatedBy': null,
  'occurredOn': '2026-12-12',
  'createdAt': '2026-12-12T10:00:00.000Z',
  'deleted': false,
  'deletedBy': null,
  'shares': [
    {'userId': meId, 'paise': 1000},
  ],
  'fileIds': <Object?>[],
});
