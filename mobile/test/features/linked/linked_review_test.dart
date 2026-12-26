import 'dart:async';

import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/linked/linked_group_widgets.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/linked/linked_review_page.dart';
import 'package:fincy/features/linked/linked_suggestions_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/widgets/swipe_deck.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';

const _tall = Size(390, 2400);

/// Ravi (newest first it is second): 600 out, 500 back, 500 back, one day.
List<IncomingSms> _ravi() => [
  fixtureSms('slice_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 6)),
  fixtureSms('icici_upi_credit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
  fixtureSms(
    'icici_upi_credit',
    receivedAt: DateTime.utc(2026, 12, 5, 12),
    rename: {'400000000012': '400000000212'},
  ),
];

/// Another person's chain, a day later, with its own references.
List<IncomingSms> _other(String who, String tag, {int day = 6}) {
  final rename = {
    'RAVI KUMAR': who,
    '400000000003':
        '4000000$tag'
        '03',
    '400000000012':
        '4000000$tag'
        '12',
  };
  return [
    fixtureSms(
      'slice_upi_sent',
      receivedAt: DateTime.utc(2026, 12, day, 6),
      rename: rename,
    ),
    fixtureSms(
      'icici_upi_credit',
      receivedAt: DateTime.utc(2026, 12, day, 9),
      rename: rename,
    ),
  ];
}

Finder _text(String t) => find.text(t, findRichText: true);

final _review = find.byKey(const ValueKey('link-review'));
final _club = find.byKey(const ValueKey('review-club'));
final _keep = find.byKey(const ValueKey('review-keep'));

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

Future<FincyEngine> _open(
  WidgetTester tester, {
  List<IncomingSms> messages = const [],
  String location = Routes.linkedReview,
  Size size = _tall,
  double textScale = 1,
  bool dark = true,
}) async {
  final engine = await openEngine(tester, messages: messages);
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    size: size,
    textScale: textScale,
    dark: dark,
  );
  return engine;
}

Future<List<LinkSuggestion>> _groups(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLinkSuggestions().first))!;

LinkedSilverButton _clubButton(WidgetTester tester) => tester.widget(_club);

void main() {
  // Where a label wraps depends on the real letters.
  setUpAll(() async {
    final font = FontLoader('Geist');
    for (final w in ['Light', 'Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/Geist-$w.ttf'));
    }
    await font.load();
  });

  group('Review button', () {
    shellTest('shows on the Insights row and opens the review', (tester) async {
      await _open(tester, messages: _ravi(), location: Routes.insights);
      expect(find.byType(InsightsPage), findsOneWidget);
      expect(_review, findsOneWidget);
      expect(_text('Review'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Review linked payments one by one'),
        findsOneWidget,
      );
      expect(tester.getSize(_review).height, greaterThanOrEqualTo(48));
      await _tap(tester, _review);
      expect(find.byType(LinkedReviewPage), findsOneWidget);
      expect(_text('Review linked payments'), findsOneWidget);
    });

    shellTest('is absent on Home when nothing waits', (tester) async {
      await _open(tester, location: Routes.insights);
      expect(_review, findsNothing);
    });

    shellTest('shows on the list page and opens the review', (tester) async {
      await _open(tester, messages: _ravi(), location: Routes.linked);
      expect(find.byType(LinkedSuggestionsPage), findsOneWidget);
      expect(_review, findsOneWidget);
      await _tap(tester, _review);
      expect(find.byType(LinkedReviewPage), findsOneWidget);
    });

    shellTest('is absent on the list page when nothing waits', (tester) async {
      await _open(tester, location: Routes.linked);
      expect(_review, findsNothing);
    });
  });

  group('review page', () {
    shellTest('shows the first suggestion in full with a counter', (
      tester,
    ) async {
      await _open(tester, messages: [..._ravi(), ..._other('ASHA NAIR', '99')]);
      expect(find.byType(LinkedReviewPage), findsOneWidget);
      expect(_text('1 of 2'), findsOneWidget);
      // Newest group first.
      expect(_text('ASHA NAIR'), findsOneWidget);
      expect(_text('A'), findsOneWidget);
      expect(find.byKey(const ValueKey('linked-hero-net')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('linked-total-received')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('linked-total-paid')), findsOneWidget);
      expect(_text('Payments in this group'), findsOneWidget);
      expect(_text('Received from ASHA NAIR'), findsOneWidget);
      expect(_text('Paid to ASHA NAIR'), findsOneWidget);
      expect(_text('Count 2 as one'), findsWidgets);
      expect(
        find.descendant(of: _keep, matching: _text('Keep separate')),
        findsOneWidget,
      );
      expect(tester.getSize(_club).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(_keep).height, greaterThanOrEqualTo(48));
    });

    shellTest('the next card shows its person from the first frame of the '
        'flight on, before the answer is written', (tester) async {
      await _open(tester, messages: [..._ravi(), ..._other('ASHA NAIR', '99')]);
      expect(_text('RAVI KUMAR'), findsNothing); // an empty surface behind
      await tester.tap(_club);
      await tester.pump(); // the flight starts
      expect(_text('RAVI KUMAR'), findsWidgets);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_text('RAVI KUMAR'), findsWidgets);
      }
      expect(_text('ASHA NAIR'), findsWidgets); // still flying
      await _settle(tester);
    });

    shellTest('the side previews say what each swipe does', (tester) async {
      await _open(tester, messages: [..._ravi(), ..._other('ASHA NAIR', '99')]);
      expect(_text('Keep separate'), findsWidgets);
      expect(_text('Count 2 as one'), findsWidgets);
      await _tap(tester, find.byKey(const ValueKey('review-select-all')));
      expect(_text('Pick 2 or more'), findsOneWidget);
    });

    shellTest('club sends only the ticked payments and the counter moves', (
      tester,
    ) async {
      final engine = await _open(
        tester,
        messages: [..._ravi(), ..._other('ASHA NAIR', '99')],
      );
      // Asha first: keep her separate, then Ravi's three are on top.
      await _tap(tester, _keep);
      expect(_text('2 of 2'), findsOneWidget);
      expect(_text('RAVI KUMAR'), findsOneWidget);
      final ravi = (await _groups(tester, engine)).single;
      expect(ravi.members, hasLength(3));
      expect(_text('Count 3 as one'), findsWidgets);

      final dropped = ravi.members.first.id;
      await _tap(tester, find.byKey(ValueKey('linked-check-$dropped')));
      expect(_text('Count 2 as one'), findsWidgets);
      await _tap(tester, _club);

      final detail = (await tester.runAsync(
        () => engine.groupDetail(ravi.id),
      ))!;
      final clubbed = {
        for (final m in detail.members)
          if (m.groupStatus == GroupStatus.clubbed) m.id,
      };
      expect(clubbed, {for (final m in ravi.members) m.id}..remove(dropped));
      expect(_text('All linked payments reviewed'), findsOneWidget);
      expect(_text('1 counted as one · 1 kept separate'), findsOneWidget);
    });

    shellTest('a row opens its payment, the checkbox only ticks', (
      tester,
    ) async {
      final engine = await _open(tester, messages: _ravi());
      final s = (await _groups(tester, engine)).single;
      final id = s.members.first.id;
      final row = find.byKey(ValueKey('review-member-${s.id}-$id'));
      await _tap(tester, find.byKey(ValueKey('linked-check-$id')));
      expect(find.byType(LinkedReviewPage), findsOneWidget);
      expect(_text('Count 2 as one'), findsWidgets);

      await _tap(tester, row);
      expect(find.byType(LinkedReviewPage), findsNothing);
      expect(find.byType(TransactionPage), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(LinkedReviewPage), findsOneWidget);
      expect(_text('Count 2 as one'), findsWidgets);
      expect(_text('1 of 1'), findsOneWidget);
    });

    shellTest('keep separate keeps the group apart', (tester) async {
      final engine = await _open(tester, messages: _other('ASHA NAIR', '99'));
      final asha = (await _groups(tester, engine)).single;
      await _tap(tester, _keep);
      final detail = (await tester.runAsync(
        () => engine.groupDetail(asha.id),
      ))!;
      expect(detail.members.first.groupStatus, isNull);
      expect(_text('0 counted as one · 1 kept separate'), findsOneWidget);
    });

    shellTest('club is blocked under two ticked, select all brings it back', (
      tester,
    ) async {
      await _open(tester, messages: _other('ASHA NAIR', '99'));
      final toggle = find.byKey(const ValueKey('review-select-all'));
      expect(_text('Deselect all'), findsOneWidget);
      await _tap(tester, toggle);
      expect(_text('Select all'), findsOneWidget);
      expect(_clubButton(tester).onTap, isNull);
      expect(_text('Pick 2 or more'), findsOneWidget);

      final deck = tester.widget<SwipeDeck<LinkSuggestion>>(
        find.byType(SwipeDeck<LinkSuggestion>),
      );
      final s = deck.items.first;
      expect(deck.canSwipe!(s, SwipeDirection.right), isFalse);
      expect(deck.canSwipe!(s, SwipeDirection.left), isTrue);
      expect(deck.blockedHint!(s, SwipeDirection.right), 'Pick 2 or more');
      expect(deck.leftLabel, 'Keep separate');
      expect(deck.rightLabel, 'Count as one');

      await _tap(tester, toggle);
      expect(_clubButton(tester).onTap, isNotNull);
      expect(_text('Count 2 as one'), findsWidgets);
    });

    shellTest('a suggestion that arrives mid-review joins at the end', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: _other('ASHA NAIR', '99'),
      );
      final asha = (await _groups(tester, engine)).single;
      final meera = LinkSuggestion(
        id: 99,
        counterparty: 'MEERA SHAH',
        members: asha.members,
        net: asha.net,
        netDirection: asha.netDirection,
      );
      final feed = StreamController<List<LinkSuggestion>>();
      addTearDown(feed.close);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.linkedReview,
        size: _tall,
        settle: false,
        overrides: [linkSuggestionsProvider.overrideWith((_) => feed.stream)],
      );
      feed.add([asha]);
      await tester.pumpAndSettle();
      expect(_text('1 of 1'), findsOneWidget);
      feed.add([asha, meera]);
      await tester.pumpAndSettle();
      expect(_text('1 of 2'), findsOneWidget);
      // The card on top did not change.
      expect(_text('ASHA NAIR'), findsOneWidget);
      expect(_text('MEERA SHAH'), findsNothing);
    });

    shellTest('a suggestion that is gone or changed does not stay stale', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: _other('ASHA NAIR', '99'),
      );
      final asha = (await _groups(tester, engine)).single;
      LinkSuggestion meera(int count) => LinkSuggestion(
        id: 99,
        counterparty: 'MEERA SHAH',
        members: [...asha.members, ...asha.members].sublist(0, count),
        net: asha.net,
        netDirection: asha.netDirection,
      );
      final feed = StreamController<List<LinkSuggestion>>();
      addTearDown(feed.close);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.linkedReview,
        size: _tall,
        settle: false,
        overrides: [linkSuggestionsProvider.overrideWith((_) => feed.stream)],
      );
      feed.add([asha, meera(2)]);
      await tester.pumpAndSettle();
      expect(_text('1 of 2'), findsOneWidget);
      // Answered elsewhere: it leaves; the other one shows as it now is.
      feed.add([meera(1)]);
      await tester.pumpAndSettle();
      expect(_text('ASHA NAIR'), findsNothing);
      expect(_text('MEERA SHAH'), findsOneWidget);
      expect(_text('1 of 1'), findsOneWidget);
      // The tick count follows the payments the group has now.
      expect(_text('Pick 2 or more'), findsOneWidget);
    });

    shellTest('a card whose save fails comes back with the message', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: _other('ASHA NAIR', '99'),
      );
      final asha = (await _groups(tester, engine)).single;
      final feed = StreamController<List<LinkSuggestion>>();
      addTearDown(feed.close);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.linkedReview,
        size: _tall,
        settle: false,
        overrides: [linkSuggestionsProvider.overrideWith((_) => feed.stream)],
      );
      feed.add([asha]);
      await tester.pumpAndSettle();
      await tester.runAsync(engine.close);
      await _tap(tester, _keep);
      expect(_text('Could not save that. Try again.'), findsOneWidget);
      expect(_text('ASHA NAIR'), findsOneWidget);
      expect(_text('1 of 1'), findsOneWidget);
      expect(_keep, findsOneWidget);
    });

    shellTest('done: Done goes back to where Review was opened', (
      tester,
    ) async {
      await _open(
        tester,
        messages: _other('ASHA NAIR', '99'),
        location: Routes.linked,
      );
      await _tap(tester, _review);
      await _tap(tester, _keep);
      expect(_text('All linked payments reviewed'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      await _tap(tester, find.text('Done'));
      expect(find.byType(LinkedReviewPage), findsNothing);
    });

    shellTest('done with no route behind goes home', (tester) async {
      await _open(tester, messages: _other('ASHA NAIR', '99'));
      await _tap(tester, _keep);
      final done = find.text('Done');
      expect(done, findsOneWidget);
      await _tap(tester, done);
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('nothing waiting reads so', (tester) async {
      await _open(tester);
      expect(_text('Nothing to decide right now.'), findsOneWidget);
      expect(_club, findsNothing);
      await _tap(tester, find.text('Done'));
      expect(find.byType(LinkedReviewPage), findsNothing);
    });

    for (final dark in [true, false]) {
      shellTest('320 dp and 2.0 text do not overflow (dark: $dark)', (
        tester,
      ) async {
        await _open(
          tester,
          messages: [..._ravi(), ..._other('ASHA NAIR', '99')],
          size: smallPhone,
          textScale: 2,
          dark: dark,
        );
        expect(tester.takeException(), isNull);
        expect(_club, findsOneWidget);
        expect(find.bySemanticsLabel('Keep separate'), findsWidgets);
        expect(find.bySemanticsLabel('Count 2 as one'), findsWidgets);
        expect(find.bySemanticsLabel(RegExp('1 of 2')), findsOneWidget);
      });
    }

    shellTest('the Insights row fits at 320 dp and 2.0 text', (tester) async {
      await _open(
        tester,
        messages: _ravi(),
        location: Routes.insights,
        size: smallPhone,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(_review, findsOneWidget);
    });
  });

  group('states', () {
    shellTest('loading, then error with retry', (tester) async {
      final engine = await openEngine(tester);
      var fail = true;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.linkedReview,
        settle: false,
        overrides: [
          linkSuggestionsProvider.overrideWith(
            (ref) => fail
                ? Stream<List<LinkSuggestion>>.error(StateError('x'))
                : const Stream<List<LinkSuggestion>>.empty(),
          ),
        ],
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Try again'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
