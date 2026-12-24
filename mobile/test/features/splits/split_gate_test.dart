import 'dart:async';

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/splits/split_gate.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';
import '../../support/amount_field.dart';

const _allowance = '/v1/splits/allowance';
const _ticket = '/v1/splits/ticket';

FakeApi _api(FakeReply allowance) => splitsApi()
  ..on('GET', _allowance, (_) => allowance)
  ..on('POST', _ticket, (_) => const FakeReply(200, {'ticket': 'tk-1'}))
  ..on('POST', '/v1/splits', (_) => FakeReply(201, expense()));

FakeReply _step(String step, int today) =>
    FakeReply(200, {'step': step, 'splitsToday': today});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final _amount = find.widgetWithText(TextField, 'Amount (₹)');
final _continue = find.byKey(const ValueKey('split-wait-continue'));

void main() {
  group('the wait before the split form', () {
    for (final (name, reply) in [
      ('offline or a server error', const FakeReply(500, {'error': 'x'})),
      ('a server without the route', const FakeReply(404, {'error': 'x'})),
      ('a free split left', _step('open', 1)),
    ]) {
      shellTest('$name opens the form', (tester) async {
        final api = _api(reply);
        await openSplits(tester, api, location: '/split/new');
        expect(_amount, findsOneWidget);
        expect(find.byType(SplitWaitView), findsNothing);
        expect(api.count('GET', _allowance), 1);
        expect(api.count('POST', _ticket), 0);
      });
    }

    shellTest('an allowance that never answers opens the form', (tester) async {
      final api = _api(_step('limit', 5));
      api.gate = Completer<void>().future;
      await openSplits(tester, api, location: '/split/new');
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.byType(SplitLimitView), findsNothing);
      expect(find.byType(NewSplitPage), findsOneWidget);
    });

    shellTest('a wait runs first, then the form; saving sends the ticket '
        'with no second wait', (tester) async {
      final api = _api(_step('wait', 3));
      await openSplits(tester, api, location: '/split/new');
      expect(find.text('4th split today'), findsOneWidget);
      expect(_amount, findsNothing);
      expect(tester.widget<FincyButton>(_continue).onPressed, isNull);
      await tester.pump(const Duration(seconds: 10));
      await _tap(tester, _continue);
      await typeAmount(tester, '100');
      await _tap(tester, find.widgetWithText(PersonGridTile, 'Rohan Mehta'));
      await _tap(tester, find.text('Save split'));

      final post = api.requests.singleWhere(
        (r) => r.method == 'POST' && r.path == '/v1/splits',
      );
      expect((post.body! as Map)['ticket'], 'tk-1');
      expect(api.count('POST', _ticket), 1);
    });

    shellTest('giving up the wait closes the split', (tester) async {
      final api = _api(_step('wait', 4));
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, find.text('Not now'));
      expect(find.byType(SplitWaitView), findsNothing);
      expect(_amount, findsNothing);
      expect(api.count('POST', '/v1/splits'), 0);
    });

    shellTest('at the limit the form never opens', (tester) async {
      final api = _api(_step('limit', 5));
      await openSplits(tester, api, location: '/split/new');
      expect(find.text("You've used all 5 splits today"), findsOneWidget);
      expect(_amount, findsNothing);
      expect(api.count('POST', _ticket), 0);
      await _tap(tester, find.text('Not now'));
      expect(find.byType(SplitLimitView), findsNothing);
    });

    shellTest('Premium never waits', (tester) async {
      final api = _api(_step('wait', 3));
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [
          entitlementProvider.overrideWith(
            (ref) => const Entitlement(premium: true),
          ),
        ],
      );
      expect(_amount, findsOneWidget);
      expect(find.byType(SplitWaitView), findsNothing);
      expect(api.count('POST', _ticket), 0);
    });
  });
}
