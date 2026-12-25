import 'dart:async';

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/format.dart' show istDay;
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/sorting/question_when.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/fake_host_api.dart';
import '../../support/profile_harness.dart' show settleReal;
import '../../support/shell_harness.dart';
import '../../support/split_pad.dart';
import '../../support/amount_field.dart';
import '../../support/split_steps.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';
import 'alerts_harness.dart' show alertsNow, todaySms;

class _Alerts extends PaymentAlerts {
  _Alerts(super.ref, this.log, {this.fails = false});

  final List<String> log;
  final bool fails;

  @override
  Future<void> sync() async {
    log.add('sync');
    if (fails) throw StateError('sync failed');
  }
}

class _Auth implements Authenticator {
  _Auth(this.result);

  final UnlockResult result;
  int asked = 0;

  @override
  Future<UnlockResult> authenticate(String reason) async {
    asked++;
    return result;
  }
}

/// An unlock prompt that never answers: the popup stays in its opening stage.
class _Pending implements Authenticator {
  final _answer = Completer<UnlockResult>();

  @override
  Future<UnlockResult> authenticate(String reason) => _answer.future;
}

class _Rig {
  _Rig({FakeHostApi? host}) : host = host ?? FakeHostApi();

  final log = <String>[];
  final FakeHostApi host;
  final closed = <int>[];
  final opened = <String>[];
  late FincyEngine engine;
  late int id;
}

FakeApi _api() => splitsApi()
  ..reply('POST', '/v1/splits', [splitSaved])
  ..reply('POST', '/v1/splits/ticket', const [
    FakeReply(200, {'ticket': 'tk-1'}),
  ]);

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(Scaffold).first);

/// Opens the app with one payment today, ready for [_show].
Future<_Rig> _start(
  WidgetTester tester, {
  FakeApi? api,
  List<Override> overrides = const [],
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  AuthState auth = const Ready(),
  bool lock = false,
  Authenticator? authenticator,
  bool syncFails = false,
  FakeHostApi? host,
}) async {
  final rig = _Rig(host: host);
  await openSplits(
    tester,
    api ?? _api(),
    messages: todaySms([6]),
    clock: () => alertsNow,
    host: rig.host,
    dark: dark,
    textScale: textScale,
    size: size,
    overrides: [
      paymentAlertsProvider.overrideWith(
        (ref) => _Alerts(ref, rig.log, fails: syncFails),
      ),
      initialAuthStateProvider.overrideWithValue(auth),
      if (lock) initialAppLockProvider.overrideWithValue(true),
      if (authenticator != null)
        authenticatorProvider.overrideWithValue(authenticator),
      ...overrides,
    ],
  );
  rig.engine = ProviderScope.containerOf(_context(tester)).read(engineProvider);
  rig.id = (await _today(tester, rig)).first.entry.id;
  return rig;
}

/// Shows the popup for [txnId] (default: the payment) over the app.
Future<void> _show(
  WidgetTester tester,
  _Rig rig,
  PopupAction action, {
  int? txnId,
  bool reduced = true,
  bool reader = false,
  int? paise,
  String? payee,
  bool settle = true,
}) async {
  final id = txnId ?? rig.id;
  showDialog<void>(
    context: _context(tester),
    barrierDismissible: false,
    useSafeArea: false,
    builder: (_) => MediaQuery(
      data: MediaQuery.of(
        _context(tester),
      ).copyWith(disableAnimations: reduced, accessibleNavigation: reader),
      child: PaymentPopup(
        txnId: id,
        action: action,
        paise: paise,
        payee: payee,
        onClose: () => rig.closed.add(id),
        onOpenApp: rig.opened.add,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Past the time Undo stays up, when the popup closes on its own.
Future<void> _closesByItself(WidgetTester tester) async {
  await tester.pump(ShellTokens.snackActionDuration);
  await tester.pumpAndSettle();
}

Future<_Rig> _open(
  WidgetTester tester,
  PopupAction action, {
  List<Override> overrides = const [],
  bool lock = false,
  AuthState auth = const Ready(),
  Authenticator? authenticator,
  bool syncFails = false,
  FakeHostApi? host,
  bool reduced = true,
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
  FakeApi? api,
  int? txnId,
  bool reader = false,
}) async {
  final rig = await _start(
    tester,
    api: api,
    overrides: overrides,
    dark: dark,
    textScale: textScale,
    size: size,
    auth: auth,
    lock: lock,
    authenticator: authenticator,
    syncFails: syncFails,
    host: host,
  );
  await _show(
    tester,
    rig,
    action,
    txnId: txnId,
    reduced: reduced,
    reader: reader,
  );
  return rig;
}

Future<void> _saveWithRohan(WidgetTester tester) async {
  // The popup's first screen has a tab for groups and one for people.
  await tester.tap(find.byKey(const ValueKey('split-who-tab-1')));
  await tester.pumpAndSettle();
  for (final f in [
    find.widgetWithText(PersonGridTile, 'Rohan Mehta'),
    find.text('Next'),
    find.byKey(const ValueKey('split-how-done')),
    find.text('Save split'),
  ]) {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }
}

Future<List<TodayPayment>> _today(WidgetTester tester, _Rig rig) async =>
    (await tester.runAsync(
      () => rig.engine.watchTodayPayments(now: () => alertsNow).first,
    ))!;

/// Opens Groceries on the card and picks it with no subcategory.
Future<void> _groceries(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('back-chip-groceries')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('sub-just-groceries')));
}

void main() {
  group('PaymentPopup change', () {
    shellTest('shows payee, amount and time', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      expect(find.textContaining('RAJU KIRANA'), findsWidgets);
      expect(find.textContaining('₹'), findsWidgets);
      expect(find.textContaining('11:30'), findsWidgets);
      expect(rig.closed, isEmpty);
    });

    shellTest('every payment calls upsertRule with the handled id', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change);
      await _groceries(tester);
      await tester.pumpAndSettle();
      final rules = (await tester.runAsync(rig.engine.rules))!;
      expect(rules.single.category, 'groceries');
      expect(await _today(tester, rig), isEmpty);
      expect(rig.log, ['sync']);
      expect(rig.host.alertCalls, contains('ledgerChanged'));
      await _closesByItself(tester);
      expect(rig.closed, [rig.id]);
    });

    shellTest('a category with subcategories opens them in a box right under '
        'its line and saves nothing; one of them answers', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      final chip = find.byKey(const ValueKey('back-chip-groceries'));
      final box = find.byKey(const ValueKey('sub-box-groceries'));
      expect(box, findsNothing);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect((await tester.runAsync(rig.engine.rules))!, isEmpty);
      final tile = tester.getRect(chip);
      final opened = tester.getRect(box);
      expect(opened.top, greaterThanOrEqualTo(tile.bottom));
      expect(opened.top - tile.bottom, lessThan(tile.height));
      expect(
        opened.bottom,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(const ValueKey('back-new'))).dy,
        ),
      );
      // A second tap closes it.
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(box, findsNothing);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sub-groceries-dairy')));
      await tester.pumpAndSettle();
      final rules = (await tester.runAsync(rig.engine.rules))!;
      expect(rules.single.pick, 'groceries/dairy');
    });

    shellTest('just this payment calls setCategory', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.tap(find.byKey(const ValueKey('back-scope')));
      await tester.pumpAndSettle();
      await _groceries(tester);
      await tester.pumpAndSettle();
      expect((await tester.runAsync(rig.engine.rules))!, isEmpty);
      expect(await _today(tester, rig), isEmpty);
      await _closesByItself(tester);
      expect(rig.closed, [rig.id]);
    });

    shellTest('sync and ledger failures still close', (tester) async {
      final rig = await _open(
        tester,
        PopupAction.change,
        syncFails: true,
        host: _ThrowingHost(),
      );
      await _groceries(tester);
      await tester.pumpAndSettle();
      await _closesByItself(tester);
      expect(rig.closed, [rig.id]);
    });

    shellTest('a failed write shows an error and stays open', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.runAsync(rig.engine.close);
      await _groceries(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('popup-failed')), findsOneWidget);
      expect(rig.closed, isEmpty);
      expect(rig.log, isEmpty);
    });

    shellTest('a failed write can be tried again or closed', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.runAsync(rig.engine.close);
      await _groceries(tester);
      await tester.pumpAndSettle();
      expect(find.text('That did not save'), findsOneWidget);
      expect(
        find.textContaining('Your answer, Groceries for '),
        findsOneWidget,
      );
      // The write fails again: the card stays and nothing closes.
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('popup-failed')), findsOneWidget);
      expect(rig.closed, isEmpty);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
    });

    shellTest('says what was saved', (tester) async {
      final rig = await _open(tester, PopupAction.change, reduced: false);
      await _groceries(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Saved as Groceries'), findsOneWidget);
      expect(find.textContaining('RAJU KIRANA'), findsOneWidget);
      // It stays long enough to press Undo, then goes by itself.
      await tester.pump(const Duration(seconds: 2));
      expect(rig.closed, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      expect(rig.closed, [rig.id]);
    });

    shellTest('shows a check mark, then closes, with motion on', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change, reduced: false);
      await _groceries(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(rig.closed, isEmpty);
      await tester.tap(find.text('Done'));
      await tester.pump();
      expect(rig.closed, [rig.id]);
    });

    shellTest('Undo puts the payment and its rule back and asks again', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change);
      final before = (await _today(tester, rig)).first.entry.category;
      await _groceries(tester);
      await settleReal(tester);
      expect((await tester.runAsync(rig.engine.rules))!, isNotEmpty);

      await tester.tap(find.byKey(const ValueKey('popup-undo')));
      await settleReal(tester);
      expect((await tester.runAsync(rig.engine.rules))!, isEmpty);
      expect((await _today(tester, rig)).first.entry.category, before);
      expect(find.byKey(const ValueKey('back-chip-groceries')), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(rig.closed, isEmpty);
    });

    shellTest('a failed Undo says so and stays', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await _groceries(tester);
      await settleReal(tester);
      await tester.runAsync(rig.engine.close);
      await tester.tap(find.byKey(const ValueKey('popup-undo')));
      await settleReal(tester);
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(rig.closed, isEmpty);
    });

    shellTest('it does not close itself under a screen reader', (tester) async {
      final rig = await _open(tester, PopupAction.change, reader: true);
      await _groceries(tester);
      await settleReal(tester);
      await tester.pump(const Duration(seconds: 30));
      expect(rig.closed, isEmpty);
    });

    shellTest('scrim tap closes without writing', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
      expect(await _today(tester, rig), hasLength(1));
      expect(rig.log, isEmpty);
    });

    shellTest('a tap on the popup itself does not close it', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.tap(find.text('Fincy'));
      await tester.pumpAndSettle();
      expect(rig.closed, isEmpty);
    });

    shellTest('a tap on the payment opens its details in the app', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.tap(find.textContaining('What was'));
      await tester.pumpAndSettle();
      expect(rig.opened, [Routes.txn(rig.id)]);
      expect(rig.closed, [rig.id]);
    });

    shellTest('back closes without writing, once', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
      expect(await _today(tester, rig), hasLength(1));
    });

    shellTest('the back arrow closes', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.tap(find.byKey(const ValueKey('back-button')));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
    });

    shellTest('a payment that no longer shows today still works', (
      tester,
    ) async {
      final rig = await _start(tester);
      await tester.runAsync(
        () => rig.engine.markHandled(rig.id, HandledHow.yes),
      );
      await _show(tester, rig, PopupAction.change);
      expect(find.byKey(const ValueKey('back-chip-groceries')), findsWidgets);
      expect(rig.closed, isEmpty);
    });

    shellTest('a payment that does not exist closes quietly', (tester) async {
      final rig = await _open(tester, PopupAction.change, txnId: 987654);
      expect(rig.closed, [987654]);
      expect(rig.log, isEmpty);
    });

    shellTest('fits 320 dp at 200% text in the light theme', (tester) async {
      final rig = await _open(
        tester,
        PopupAction.change,
        dark: false,
        textScale: 2,
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(rig.closed, isEmpty);
    });
  });

  group('PaymentPopup categories beyond the four', () {
    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
      await settleReal(tester);
    }

    Future<String?> pickOf(WidgetTester tester, _Rig rig) async =>
        (await tester.runAsync(rig.engine.rules))!.single.pick;

    shellTest('a searched category is offered and saved', (tester) async {
      final rig = await _open(tester, PopupAction.change);
      await tester.enterText(
        find.byKey(const ValueKey('back-search')),
        'Travel',
      );
      await tester.pumpAndSettle();
      // Only matches show: the doors to a new or another one are put away.
      expect(find.byKey(const ValueKey('back-more')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('back-chip-travel')));
      await tap(tester, find.byKey(const ValueKey('sub-just-travel')));
      expect(await pickOf(tester, rig), 'travel');
      await _closesByItself(tester);
      expect(rig.closed, [rig.id]);
    });

    shellTest('"+ Add" in the box makes a subcategory and answers with it', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change);
      await tap(tester, find.byKey(const ValueKey('back-chip-groceries')));
      await tap(tester, find.byKey(const ValueKey('sub-add-groceries')));
      await tester.enterText(
        find.byKey(const ValueKey('subcategory-name')),
        'Spices',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('subcategory-save')));
      final made = (await tester.runAsync(
        rig.engine.customSubcategories,
      ))!.single;
      expect(await pickOf(tester, rig), 'groceries/${made.id}');
    });

    for (final (query, pick) in [
      ('Gifts', 'gifts'),
      ('Dairy', 'groceries/dairy'),
    ]) {
      shellTest('$pick has nothing more to choose: one tap answers', (
        tester,
      ) async {
        final rig = await _open(tester, PopupAction.change);
        await tester.enterText(
          find.byKey(const ValueKey('back-search')),
          query,
        );
        await tester.pumpAndSettle();
        await tap(tester, find.byKey(ValueKey('back-chip-$pick')));
        expect(await pickOf(tester, rig), pick);
      });
    }

    for (final (name, start) in [
      ('a name nothing matches', 'back-create'),
      ('New category', 'back-new'),
    ]) {
      shellTest('$name makes a category and answers with it', (tester) async {
        final rig = await _open(tester, PopupAction.change);
        if (start == 'back-create') {
          await tester.enterText(
            find.byKey(const ValueKey('back-search')),
            'Aquarium',
          );
          await tester.pumpAndSettle();
        }
        await tap(tester, find.byKey(ValueKey(start)));
        if (start == 'back-new') {
          await tester.enterText(
            find.byKey(const ValueKey('category-name')),
            'Aquarium',
          );
        }
        await tap(tester, find.widgetWithText(FincyButton, 'Save category'));
        final made = (await tester.runAsync(
          rig.engine.customCategories,
        ))!.single;
        expect(made.name, 'Aquarium');
        expect(await pickOf(tester, rig), made.id);
        await _closesByItself(tester);
        expect(rig.closed, [rig.id]);
      });
    }

    shellTest('More opens every category and saves the one picked', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.change);
      await tap(tester, find.byKey(const ValueKey('back-more')));
      await tap(tester, find.byKey(const ValueKey('cat-travel')));
      await tap(tester, find.byKey(const ValueKey('sub-just-travel')));
      expect(await pickOf(tester, rig), 'travel');
      await _closesByItself(tester);
      expect(rig.closed, [rig.id]);
    });
  });

  group('PaymentPopup split', () {
    shellTest('system Back goes a step back before it closes', (tester) async {
      final rig = await _open(tester, PopupAction.split);
      await tester.tap(find.byKey(const ValueKey('split-who-tab-1')));
      await tester.pumpAndSettle();
      await tapPastPad(
        tester,
        find.widgetWithText(PersonGridTile, 'Rohan Mehta'),
      );
      await splitNext(tester);
      await showWays(tester);
      await tapPastPad(
        tester,
        find.byKey(const ValueKey('split-how-amount-me')),
      );
      // The pad, then How: the popup stays.
      for (var i = 0; i < 2; i++) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(rig.closed, isEmpty);
      }
      expect(find.text('Next'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
    });

    shellTest('saves through the form, then syncs and closes', (tester) async {
      final api = _api();
      final rig = await _open(tester, PopupAction.split, api: api);
      await _saveWithRohan(tester);
      expect(api.count('POST', '/v1/splits'), 1);
      expect(await _today(tester, rig), isEmpty);
      expect(rig.log, ['sync']);
      expect(rig.host.alertCalls, contains('ledgerChanged'));
      expect(rig.closed, [rig.id]);
    });

    shellTest('says it is done, naming no category, then closes', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.split, reduced: false);
      await _saveWithRohan(tester);
      expect(find.text('Done'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(rig.closed, [rig.id]);
    });

    shellTest('the sheet names the payee and shows the card meta line', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.split);
      final entry = (await _today(tester, rig)).first.entry;
      final l10n = AppLocalizations.of(tester.element(find.byType(SplitForm)));
      expect(find.textContaining(entry.payeeLabelText(l10n)), findsWidgets);
      expect(find.text('Who is in?'), findsOneWidget);
      expect(
        find.text(
          l10n.justPaidSubLine(
            entry.bank,
            entry.methodLabel(l10n),
            questionWhen(l10n, entry.occurredAt, alertsNow),
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(FincyBottomSheet), findsOneWidget);
    });

    shellTest('a tap on the payment opens its details in the app', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.split);
      await tester.tap(find.byKey(const ValueKey('split-open-payment')));
      await tester.pumpAndSettle();
      expect(rig.opened, [Routes.txn(rig.id)]);
    });

    shellTest('the limit opens the paywall in the app', (tester) async {
      final api = splitsApi()
        ..reply('POST', '/v1/splits', const [
          FakeReply(402, {'error': 'split_limit'}),
        ]);
      final rig = await _open(tester, PopupAction.split, api: api);
      await _saveWithRohan(tester);
      await tester.tap(find.text('See Premium'));
      await tester.pumpAndSettle();
      expect(rig.opened, [Routes.paywall]);
      expect(rig.closed, [rig.id]);
      expect(rig.log, isEmpty);
    });

    shellTest('signed out: sign in to split and Open Fincy', (tester) async {
      final rig = await _open(
        tester,
        PopupAction.split,
        auth: const SignedOut(),
      );
      expect(find.text('Sign in to split'), findsOneWidget);
      expect(find.text('Your number is how friends find you.'), findsOneWidget);
      await tester.tap(find.text('Open Fincy'));
      await tester.pumpAndSettle();
      expect(rig.opened, [Routes.home]);
      expect(rig.closed, [rig.id]);
    });

    shellTest('signed out change says so too', (tester) async {
      final rig = await _open(
        tester,
        PopupAction.change,
        auth: const SignedOut(),
      );
      expect(find.text('Sign in to change the category'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
      expect(rig.opened, isEmpty);
    });

    shellTest('fits 320 dp at 200% text in the light theme', (tester) async {
      final rig = await _open(
        tester,
        PopupAction.split,
        dark: false,
        textScale: 2,
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(rig.closed, isEmpty);
    });
  });

  group('PaymentPopup opening stage', () {
    Future<void> opening(
      WidgetTester tester,
      PopupAction action, {
      int? paise,
      String? payee,
    }) async {
      final rig = await _start(
        tester,
        lock: true,
        auth: const Locked(),
        authenticator: _Pending(),
      );
      await _show(
        tester,
        rig,
        action,
        paise: paise,
        payee: payee,
        settle: false,
      );
      await tester.pump();
    }

    shellTest('split: the header, blank chips and a disabled Save, no loader', (
      tester,
    ) async {
      await opening(tester, PopupAction.split, paise: 120000, payee: 'Diya');
      expect(find.text('Split ₹1,200 · Diya'), findsOneWidget);
      expect(find.byKey(const Key('split-chip-placeholder')), findsNWidgets(3));
      expect(
        tester
            .widget<FincyButton>(find.widgetWithText(FincyButton, 'Save split'))
            .onPressed,
        isNull,
      );
      expect(find.textContaining('Loading'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    shellTest('split: starts from the bank amount and the payment day', (
      tester,
    ) async {
      final rig = await _open(tester, PopupAction.split);
      final entry = (await tester.runAsync(
        () => rig.engine.watchLedger().first,
      ))!.first;
      final args = tester.widget<SplitForm>(find.byType(SplitForm)).args;
      expect(args.paise, entry.paidAmount.value);
      expect(args.occurredOn, istDay(entry.occurredAt));
    });

    shellTest('split: the header rounds to whole rupees', (tester) async {
      await opening(tester, PopupAction.split, paise: 12050, payee: 'Diya');
      expect(find.text('Split ₹121 · Diya'), findsOneWidget);
    });

    shellTest('split without the notification text has no title', (
      tester,
    ) async {
      await opening(tester, PopupAction.split);
      expect(find.textContaining('Split ₹'), findsNothing);
      expect(find.byKey(const Key('split-chip-placeholder')), findsNWidgets(3));
      expect(find.textContaining('Loading'), findsNothing);
    });

    shellTest('change: two blank rows, no loader', (tester) async {
      await opening(tester, PopupAction.change);
      expect(
        find.byKey(const ValueKey('popup-row-placeholder')),
        findsNWidgets(2),
      );
      expect(find.textContaining('Loading'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    shellTest('no loading text while the payment loads either', (tester) async {
      final rig = await _start(tester);
      await _show(
        tester,
        rig,
        PopupAction.split,
        paise: 120000,
        payee: 'Diya',
        settle: false,
      );
      for (var i = 0; i < 3; i++) {
        expect(find.textContaining('Loading'), findsNothing);
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pumpAndSettle();
    });
  });

  group('PaymentPopup swipe down', () {
    final grab = find.byKey(const ValueKey('sheet-grab'));

    for (final action in PopupAction.values) {
      // The split sheet's loading shimmer never settles with motion on.
      for (final reduced
          in action == PopupAction.split ? [true] : [true, false]) {
        shellTest('a drag down on the ${action.name} sheet closes once '
            '(reduced motion: $reduced)', (tester) async {
          final rig = await _open(tester, action, reduced: reduced);
          await tester.drag(grab, const Offset(0, 500));
          await tester.pumpAndSettle();
          expect(rig.closed, [rig.id]);
        });
      }
    }

    shellTest('a short drag on the sheet does not close it', (tester) async {
      final rig = await _open(tester, PopupAction.change, reduced: false);
      await tester.drag(grab, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(rig.closed, isEmpty);
    });

    shellTest('a drag down on the opening-stage sheet closes', (tester) async {
      final rig = await _start(tester);
      await _show(tester, rig, PopupAction.split, paise: 12000, payee: 'RAJU');
      await tester.drag(grab.first, const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(rig.closed, [rig.id]);
    });
  });

  group('PaymentPopup app lock', () {
    shellTest('a failed unlock closes without opening the payment', (
      tester,
    ) async {
      final auth = _Auth(UnlockResult.failed);
      final rig = await _open(
        tester,
        PopupAction.change,
        lock: true,
        auth: const Locked(),
        authenticator: auth,
      );
      expect(auth.asked, 1);
      expect(rig.closed, [rig.id]);
      expect(find.byKey(const ValueKey('back-chip-groceries')), findsNothing);
      expect(await _today(tester, rig), hasLength(1));
    });

    shellTest('a passed unlock opens the picker', (tester) async {
      final auth = _Auth(UnlockResult.success);
      final rig = await _open(
        tester,
        PopupAction.change,
        lock: true,
        auth: const Locked(),
        authenticator: auth,
      );
      expect(auth.asked, 1);
      expect(rig.closed, isEmpty);
      expect(find.byKey(const ValueKey('back-chip-groceries')), findsWidgets);
    });
  });
}

class _ThrowingHost extends FakeHostApi {
  @override
  Future<void> ledgerChangedElsewhere() async =>
      throw PlatformException(code: 'gone');
}
