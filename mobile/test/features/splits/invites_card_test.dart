import 'package:fincy/features/splits/splits_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _rohan = {'userId': rohanId, 'name': 'Rohan Mehta', 'orbHue': 'cyan'};
const _me = {'userId': meId, 'name': 'Aarav'};

Map<String, Object?> _invite(String id, {String? group, Object? inviter}) => {
  'id': id,
  'groupId': ?(group == null ? null : flatId),
  'groupName': group,
  'inviter': inviter ?? _rohan,
  'invitee': _me,
  'status': 'pending',
  'createdAt': '2026-12-12T10:00:00.000Z',
};

/// A backend whose `GET /v1/invites` answers [incoming] until an invite is
/// answered, like the server.
FakeApi _api(List<Map<String, Object?>> incoming) {
  final api = splitsApi();
  api.on(
    'GET',
    '/v1/invites',
    (_) => FakeReply(200, {'incoming': incoming, 'outgoing': <Object?>[]}),
  );
  for (final verb in ['accept', 'reject']) {
    for (final i in incoming.toList()) {
      api.on('POST', '/v1/invites/${i['id']}/$verb', (_) {
        incoming.removeWhere((x) => x['id'] == i['id']);
        return FakeReply(200, {...i, 'status': '${verb}ed'});
      });
    }
  }
  return api;
}

/// Opens Splits and follows its invites row.
Future<void> _openInvites(WidgetTester tester, FakeApi api) async {
  await openSplits(tester, api);
  await tester.tap(find.byKey(const ValueKey('invites-row')));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('invites card', () {
    shellTest('rows say who added or wants to split, with Accept and Reject', (
      tester,
    ) async {
      await _openInvites(
        tester,
        _api([_invite('i1', group: 'Goa trip'), _invite('i2')]),
      );
      expect(find.text('Join Goa trip'), findsOneWidget);
      expect(find.text('Split with me'), findsOneWidget);
      expect(find.textContaining('Rohan Mehta · '), findsNWidgets(2));
      expect(find.text('Accept'), findsNWidgets(2));
      expect(find.text('Reject'), findsNWidgets(2));
    });

    shellTest('no invites: no row and no card', (tester) async {
      await openSplits(tester, _api([]));
      expect(find.byKey(const ValueKey('invites-row')), findsNothing);
      expect(find.byKey(const ValueKey('invites-card')), findsNothing);
    });

    shellTest('invites card accept calls accept and refreshes', (tester) async {
      final api = _api([_invite('i1', group: 'Goa trip')]);
      await _openInvites(tester, api);
      final groups = api.count('GET', '/v1/groups');
      final balances = api.count('GET', '/v1/balances');
      await _tap(tester, find.text('Accept'));
      expect(api.count('POST', '/v1/invites/i1/accept'), 1);
      expect(find.text('Join Goa trip'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('splits-back')));
      await tester.pumpAndSettle();
      expect(find.byType(SplitsPage), findsOneWidget);
      // Read again for the tab.
      expect(api.count('GET', '/v1/groups'), greaterThan(groups));
      expect(api.count('GET', '/v1/balances'), greaterThan(balances));
    });

    shellTest('reject removes row', (tester) async {
      final api = _api([_invite('i1'), _invite('i2', group: 'Goa trip')]);
      await _openInvites(tester, api);
      await tester.tap(find.text('Reject').first);
      await tester.pumpAndSettle();
      expect(api.count('POST', '/v1/invites/i1/reject'), 1);
      expect(find.text('Split with me'), findsNothing);
      expect(find.text('Join Goa trip'), findsOneWidget);
    });

    shellTest('a full group says so, not to try again', (tester) async {
      final api = _api([_invite('i1')])
        ..on(
          'POST',
          '/v1/invites/i1/accept',
          (_) => const FakeReply(409, {'error': 'group_full'}),
        );
      await _openInvites(tester, api);
      await _tap(tester, find.text('Accept'));
      expect(
        find.text('This group is full. Ask someone in it to make room.'),
        findsOneWidget,
      );
    });

    shellTest('a failed answer keeps the row and says so', (tester) async {
      final api = _api([_invite('i1')])
        ..on('POST', '/v1/invites/i1/accept', (_) => const FakeReply(500, {}));
      await _openInvites(tester, api);
      await _tap(tester, find.text('Accept'));
      expect(find.text('Split with me'), findsOneWidget);
      expect(
        find.text('Could not answer the invite. Try again.'),
        findsOneWidget,
      );
    });
  });

  group('home banner', () {
    shellTest('home banner count', (tester) async {
      await openSplits(
        tester,
        _api([_invite('i1'), _invite('i2', group: 'Goa trip')]),
        location: '/home',
      );
      expect(find.text('2 split invites'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('invites-banner')));
      await tester.pumpAndSettle();
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('one invite reads in the singular, none shows no banner', (
      tester,
    ) async {
      await openSplits(tester, _api([_invite('i1')]), location: '/home');
      expect(find.text('1 split invite'), findsOneWidget);
    });

    shellTest('no invites: no banner', (tester) async {
      await openSplits(tester, _api([]), location: '/home');
      expect(find.byKey(const ValueKey('invites-banner')), findsNothing);
    });
  });
}
