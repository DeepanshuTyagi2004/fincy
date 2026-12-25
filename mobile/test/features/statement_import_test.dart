import 'dart:io';

import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/features/statement/statement_copy.dart';
import 'package:fincy/features/statement/statement_pdf.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/profile_harness.dart' show settleReal;
import '../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

/// A Canara statement: the 2,000 debit is already in Fincy (the SMS below),
/// four rows are new and the last row's amount does not match its balance.
const _statement = '''
Canara Bank
Account No : XXXXXXX1234
Opening Balance 25,000.00
01-12-2026 UPI DEBIT 2,000.00 23,000.00
02-12-2026 SALARY CREDIT 1,00,000.00 1,23,000.00
03-12-2026 UPI DEBIT to RAVI KUMAR 500.00 1,22,500.00
04-12-2026 UPI DEBIT 700.00 1,21,800.00
05-12-2026 UPI DEBIT 300.00 1,21,500.00
06-12-2026 UPI DEBIT 999.00 1,21,000.00
''';

/// The same statement with no bank named in its header.
final _noBank = _statement
    .replaceFirst('Canara Bank\n', 'Statement of Account\n')
    .replaceFirst('Account No : XXXXXXX1234\n', '');

final _already = IncomingSms(
  sender: 'VM-CANBNK',
  body: RawText(
    'An amount of INR 2000.00 has been DEBITED to your account XXX1234 on '
    '1/12/2026. Total Avail.bal INR 23000.00. Dial 1930 to report cyber '
    'fraud- Canara Bank',
  ),
  receivedAt: DateTime.utc(2026, 12, 1, 5),
);

class _FakePdf implements StatementPdf {
  _FakePdf(this.pages, {this.password, this.error, this.crash});

  final List<String> pages;

  /// The password that opens the file; null when it is not locked.
  final String? password;
  final StatementPdfError? error;

  /// Any other failure while reading.
  final Object? crash;
  final asked = <bool>[];
  String? openedPath;

  @override
  Future<List<String>> pagesOf(
    String path, {
    required Future<String?> Function(bool wrongBefore) password,
  }) async {
    openedPath = path;
    if (error case final e?) throw e;
    if (crash case final c?) throw c;
    final locked = this.password;
    if (locked != null) {
      var wrong = false;
      while (true) {
        asked.add(wrong);
        final given = await password(wrong);
        if (given == null) throw StatementPdfError.cancelled;
        if (given == locked) break;
        wrong = true;
      }
    }
    return pages;
  }
}

Future<(FincyEngine, _FakePdf)> _open(
  WidgetTester tester,
  _FakePdf pdf, {
  String? picked = '/storage/statement.pdf',
  List<IncomingSms> messages = const [],
  TargetPlatform? platform,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final engine = await openEngine(tester, messages: messages);
  await pumpApp(
    tester,
    engine,
    now: _now,
    size: size,
    textScale: textScale,
    initialLocation: '/import-statement',
    platform: platform,
    reducedMotion: true,
    overrides: [
      statementPdfProvider.overrideWithValue(pdf),
      statementFilePickerProvider.overrideWithValue(() async => picked),
    ],
  );
  await settleReal(tester);
  return (engine, pdf);
}

Future<void> _choose(WidgetTester tester) async {
  await tester.tap(find.text('Choose PDF'));
  await settleReal(tester);
}

final _use = find.byKey(const ValueKey('statement-use-bank'));

Future<void> _change(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('statement-change')));
  await tester.tap(find.byKey(const ValueKey('statement-change')));
  await settleReal(tester);
}

typedef _Row = ({String bank, String? account});

Future<List<_Row>> _ledger(WidgetTester tester, FincyEngine engine) async =>
    (await tester.runAsync(() async {
      final rows = await engine.database
          .select(engine.database.transactions)
          .get();
      return [for (final r in rows) (bank: r.bank, account: r.accountLast4)];
    }))!;

final _add4 = find.text('Add 4 payments');
final _add5 = find.text('Add 5 payments');

/// A Canara statement with [count] payments, all new.
String _long(int count) => [
  'Canara Bank',
  'Account No : XXXXXXX1234',
  'Opening Balance 25,000.00',
  for (var i = 1; i <= count; i++)
    '0$i-12-2026 UPI DEBIT to PAYEE$i 100.00 ${25000 - 100 * i}.00',
  '',
].join('\n');

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  group('Statement import', () {
    shellTest('the first screen fits 320 x 568 at text scale 2', (
      tester,
    ) async {
      await _open(
        tester,
        _FakePdf([_statement]),
        size: const Size(320, 568),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('not kept or sent'), findsOneWidget);
    });

    shellTest('pick, preview and import', (tester) async {
      final (engine, pdf) = await _open(
        tester,
        _FakePdf([_statement]),
        messages: [_already],
      );
      expect(find.textContaining('not kept or sent'), findsOneWidget);
      await _choose(tester);
      expect(pdf.openedPath, '/storage/statement.pdf');
      expect(find.text('Canara Bank'), findsOneWidget);
      expect(find.text('••1234'), findsOneWidget);
      expect(find.text('Fincy missed 4 payments'), findsOneWidget);
      expect(find.text('1 Dec 2026 to 5 Dec 2026'), findsOneWidget);
      expect(
        find.text('1 already in Fincy · 1 row couldn\'t be read'),
        findsOneWidget,
      );
      await tester.tap(_add4);
      await settleReal(tester);
      expect(await _ledger(tester, engine), hasLength(5));
      expect(find.text('Added 4 payments from your statement'), findsOneWidget);
    });

    shellTest('only the ticked rows are added; the rest are offered again', (
      tester,
    ) async {
      final (engine, _) = await _open(
        tester,
        _FakePdf([_statement]),
        messages: [_already],
        size: const Size(390, 2000),
      );
      await _choose(tester);
      expect(find.byType(FincyCheck), findsNWidgets(4));
      expect(find.byKey(const ValueKey('statement-total')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('statement-tick-all')));
      await tester.pumpAndSettle();
      final none = find.widgetWithText(FincyButton, 'Add 0 payments');
      expect(tester.widget<FincyButton>(none).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('statement-tick-all')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(FincyCheck).first);
      await tester.tap(find.byType(FincyCheck).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 3 payments'));
      await settleReal(tester);
      expect(await _ledger(tester, engine), hasLength(4));
    });

    shellTest('locked PDF asks for the password and asks again when wrong', (
      tester,
    ) async {
      final (_, pdf) = await _open(
        tester,
        _FakePdf([_statement], password: 'secret'),
      );
      await _choose(tester);
      expect(find.text('This statement has a password'), findsOneWidget);
      expect(find.text('That password did not work. Try again.'), findsNothing);
      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(find.text('Open statement'));
      await settleReal(tester);
      expect(find.text('That password did not work. Try again.'), findsOne);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isTrue);
      expect(field.controller!.text, isEmpty);
      await tester.enterText(find.byType(TextField), 'secret');
      await tester.tap(find.text('Open statement'));
      await settleReal(tester);
      expect(pdf.asked, [false, true]);
      expect(find.text('Canara Bank'), findsOneWidget);
      expect(find.text('This statement has a password'), findsNothing);
    });

    shellTest('cancel at the password goes back with nothing added', (
      tester,
    ) async {
      final (engine, _) = await _open(
        tester,
        _FakePdf([_statement], password: 'secret'),
      );
      await _choose(tester);
      await tester.tap(find.text('Cancel'));
      await settleReal(tester);
      expect(find.text('Choose PDF'), findsOneWidget);
      expect(find.text('Canara Bank'), findsNothing);
      expect(find.textContaining('read this statement'), findsNothing);
      expect(await _ledger(tester, engine), isEmpty);
    });

    shellTest('no file picked changes nothing', (tester) async {
      await _open(tester, _FakePdf([_statement]), picked: null);
      await _choose(tester);
      expect(find.text('Choose PDF'), findsOneWidget);
    });

    shellTest('a file picker that fails says the file did not open', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/import-statement',
        overrides: [
          statementFilePickerProvider.overrideWithValue(
            () async => throw StateError('no picker'),
          ),
        ],
      );
      await _choose(tester);
      expect(find.text('Fincy couldn\'t read this statement'), findsOneWidget);
    });

    shellTest('a scan shows the scan message', (tester) async {
      await _open(tester, _FakePdf(['', '  \n ']));
      await _choose(tester);
      expect(
        find.text('Fincy can read only statements downloaded from your bank.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Choose another PDF'));
      await settleReal(tester);
      expect(find.text('This PDF is a scan'), findsNothing);
      expect(find.text('Choose PDF'), findsOneWidget);
    });

    shellTest(
      'unreadable statement shows "Fincy couldn\'t read this statement"',
      (tester) async {
        await _open(tester, _FakePdf(['Dear customer, thank you.']));
        await _choose(tester);
        expect(
          find.text('Fincy couldn\'t read this statement'),
          findsOneWidget,
        );
        await tester.tap(find.text('Ask for this bank'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
      },
    );

    shellTest('a file that will not open shows the same message', (
      tester,
    ) async {
      await _open(
        tester,
        _FakePdf(const [], error: StatementPdfError.unreadable),
      );
      await _choose(tester);
      expect(find.text('Fincy couldn\'t read this statement'), findsOneWidget);
    });

    shellTest('the user can correct the account before importing', (
      tester,
    ) async {
      final (engine, _) = await _open(
        tester,
        _FakePdf([_statement]),
        messages: [_already],
      );
      await _choose(tester);
      await _change(tester);
      await tester.enterText(
        find.byKey(const ValueKey('statement-account')),
        '56',
      );
      await tester.pump();
      // Two digits are no account.
      expect(tester.widget<FincyButton>(_use).onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('statement-account')),
        '5678',
      );
      await tester.pump();
      await tester.ensureVisible(_use);
      await tester.tap(_use);
      await settleReal(tester);
      // Opened again, the chosen bank carries the digits, with Use in view.
      await _change(tester);
      expect(find.text('Canara Bank ••5678'), findsOneWidget);
      await tester.tap(_use);
      await settleReal(tester);
      // The SMS row is on account 1234, so all five readable rows are new.
      expect(
        find.text('0 already in Fincy · 1 row couldn\'t be read'),
        findsOneWidget,
      );
      await tester.tap(find.text('Add 5 payments'));
      await settleReal(tester);
      final rows = await _ledger(tester, engine);
      expect(rows.where((r) => r.account == '5678'), hasLength(5));
    });

    shellTest('a screen reader can pick the bank', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _FakePdf([_noBank]));
      await _choose(tester);
      await _change(tester);
      tester.semantics.performAction(
        find.semantics.byLabel('HDFC Bank'),
        SemanticsAction.tap,
      );
      await tester.pump();
      await tester.ensureVisible(_use);
      await tester.tap(_use);
      await settleReal(tester);
      expect(find.text('HDFC Bank'), findsOneWidget);
      semantics.dispose();
    });

    shellTest('money received only is said to be not counted', (tester) async {
      await _open(
        tester,
        _FakePdf([
          '''
Canara Bank
Account No : XXXXXXX1234
Opening Balance 25,000.00
02-12-2026 SALARY CREDIT 1,00,000.00 1,25,000.00
''',
        ]),
      );
      await _choose(tester);
      expect(find.text('received and not counted yet'), findsOneWidget);
    });

    shellTest('a statement that names no bank waits for the user to pick', (
      tester,
    ) async {
      final (engine, _) = await _open(tester, _FakePdf([_noBank]));
      await _choose(tester);
      expect(find.text('Choose your bank'), findsOneWidget);
      expect(find.textContaining('already in Fincy'), findsNothing);
      await _change(tester);
      await settleReal(tester);
      await tester.tap(find.text('HDFC Bank'));
      await tester.pump();
      await tester.ensureVisible(_use);
      await tester.tap(_use);
      await settleReal(tester);
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(
        find.text('0 already in Fincy · 1 row couldn\'t be read'),
        findsOneWidget,
      );
      await tester.tap(find.text('Add 5 payments'));
      await settleReal(tester);
      final rows = await _ledger(tester, engine);
      expect(rows.every((r) => r.bank == 'HDFC'), isTrue);
      expect(rows.every((r) => r.account == null), isTrue);
    });

    shellTest('any other failure while reading shows the same message', (
      tester,
    ) async {
      await _open(tester, _FakePdf(const [], crash: StateError('boom')));
      await _choose(tester);
      expect(find.text('Fincy couldn\'t read this statement'), findsOneWidget);
    });

    shellTest('a failed import goes back to the preview with a message', (
      tester,
    ) async {
      final (engine, _) = await _open(tester, _FakePdf([_statement]));
      await _choose(tester);
      await tester.runAsync(engine.close);
      await tester.tap(_add5);
      await settleReal(tester);
      expect(find.text('Couldn\'t add the payments. Try again.'), findsOne);
      expect(find.text('Adding payments…'), findsNothing);
      expect(_add5, findsOneWidget);
    });

    shellTest('a failed preview says so and offers no Add button', (
      tester,
    ) async {
      final (engine, _) = await _open(tester, _FakePdf([_statement]));
      await _choose(tester);
      await _change(tester);
      await tester.runAsync(engine.close);
      await tester.enterText(
        find.byKey(const ValueKey('statement-account')),
        '5678',
      );
      await tester.pump();
      await tester.ensureVisible(_use);
      await tester.tap(_use);
      await settleReal(tester);
      expect(find.text('Couldn\'t check this statement. Try again.'), findsOne);
      expect(find.textContaining('Add '), findsNothing);
    });

    shellTest('nothing new says so and offers no Add button', (tester) async {
      await _open(
        tester,
        _FakePdf([
          'Canara Bank\nAccount No : XXXXXXX1234\nOpening Balance 25,000.00\n'
              '01-12-2026 UPI DEBIT 2,000.00 23,000.00',
        ]),
        messages: [_already],
      );
      await _choose(tester);
      expect(
        find.text('Everything in this statement is already in Fincy.'),
        findsOneWidget,
      );
      expect(find.textContaining('Add '), findsNothing);
      await tester.tap(find.text('See payments'));
      await settleReal(tester);
      expect(find.byType(TransactionsPage), findsOneWidget);
    });
  });

  group('the picker\'s copy of the PDF', () {
    late Directory cache;
    setUp(() => cache = Directory.systemTemp.createTempSync('fincy_cache'));
    tearDown(() => cache.deleteSync(recursive: true));

    File pdfIn(String folder) {
      final dir = Directory('${cache.path}/$folder')
        ..createSync(recursive: true);
      return File('${dir.path}/statement.pdf')..writeAsStringSync('x');
    }

    test('a copy in the cache goes, with its emptied uuid folder', () {
      final file = pdfIn('1234-uuid');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isFalse);
      expect(file.parent.existsSync(), isFalse);
      expect(cache.existsSync(), isTrue);
    });

    test('the folder stays while it holds something else', () {
      final file = pdfIn('1234-uuid');
      File('${file.parent.path}/other.txt').writeAsStringSync('y');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isFalse);
      expect(file.parent.existsSync(), isTrue);
    });

    test('a deeper folder is emptied but never removed', () {
      final file = pdfIn('a/b');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isFalse);
      expect(file.parent.existsSync(), isTrue);
    });

    test('a file directly in the cache goes, the cache stays', () {
      final file = File('${cache.path}/statement.pdf')..writeAsStringSync('x');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isFalse);
      expect(cache.existsSync(), isTrue);
    });

    test('a file outside the cache is the user\'s own and stays', () {
      final other = Directory.systemTemp.createTempSync('fincy_user');
      addTearDown(() => other.deleteSync(recursive: true));
      final file = File('${other.path}/statement.pdf')..writeAsStringSync('x');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isTrue);
    });

    test('a sibling folder sharing the cache\'s name prefix stays', () {
      final sibling = Directory('${cache.path}-other')..createSync();
      addTearDown(() => sibling.deleteSync(recursive: true));
      final file = File('${sibling.path}/statement.pdf')
        ..writeAsStringSync('x');
      discardPickedCopy(file.path, cacheDirs: [cache.path]);
      expect(file.existsSync(), isTrue);
    });

    test('a path that climbs out of the cache stays', () {
      final other = Directory.systemTemp.createTempSync('fincy_user');
      addTearDown(() => other.deleteSync(recursive: true));
      final file = File('${other.path}/statement.pdf')..writeAsStringSync('x');
      final sneaky =
          '${cache.path}/../${other.path.split('/').last}/'
          'statement.pdf';
      discardPickedCopy(sneaky, cacheDirs: [cache.path]);
      expect(file.existsSync(), isTrue);
    });

    // #72: the iPhone picker copies into the app's temp folder, not its caches.
    test('a copy in the temp folder goes, also by its linked path', () {
      final inbox = Directory.systemTemp.createTempSync('com.fincy-Inbox');
      addTearDown(() {
        if (inbox.existsSync()) inbox.deleteSync(recursive: true);
      });
      final file = File('${inbox.path}/statement.pdf')..writeAsStringSync('x');
      discardPickedCopy(
        file.resolveSymbolicLinksSync(),
        cacheDirs: pickedCopyRoots(cache.path),
      );
      expect(file.existsSync(), isFalse);
      expect(inbox.existsSync(), isFalse);
      expect(Directory.systemTemp.existsSync(), isTrue);
    });

    test('a file already gone is no error', () {
      discardPickedCopy('${cache.path}/x/gone.pdf', cacheDirs: [cache.path]);
    });
  });

  group('search', () {
    for (final count in [7, 8]) {
      shellTest('$count rows: a search field from 8 on', (tester) async {
        await _open(
          tester,
          _FakePdf([_long(count)]),
          size: const Size(390, 2000),
        );
        await _choose(tester);
        expect(find.byType(FincyCheck), findsNWidgets(count));
        if (count < 8) {
          expect(_field, findsNothing);
          return;
        }
        await tester.enterText(_field, 'payee3');
        await tester.pumpAndSettle();
        expect(find.byType(FincyCheck), findsOneWidget);
        expect(find.text('Add 8 payments'), findsOneWidget);
        // Ticks cover the hidden rows too.
        await tester.tap(find.byKey(const ValueKey('statement-tick-all')));
        await tester.pumpAndSettle();
        expect(find.text('Add 0 payments'), findsOneWidget);
        await tester.enterText(_field, 'zzzz');
        await tester.pumpAndSettle();
        expect(find.byType(FincyCheck), findsNothing);
        expect(_none, findsOneWidget);
      });
    }

    shellTest('the bank list is searched', (tester) async {
      await _open(tester, _FakePdf([_statement]));
      await _choose(tester);
      await _change(tester);
      await tester.enterText(_field, 'kerala');
      await tester.pumpAndSettle();
      expect(find.text('Kerala Bank'), findsOneWidget);
      expect(find.text('HDFC Bank'), findsNothing);
      await tester.enterText(_field, 'zzzz');
      await tester.pumpAndSettle();
      expect(_none, findsOneWidget);
    });
  });
}
