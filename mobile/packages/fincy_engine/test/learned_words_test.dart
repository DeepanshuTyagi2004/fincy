import 'dart:convert';

import 'package:fincy_engine/src/classify/classifier.dart';
import 'package:fincy_engine/src/classify/learned_words.dart';
import 'package:fincy_engine/src/classify/shop_words.dart';
import 'package:fincy_engine/src/domain/money.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:test/test.dart';

final _words = ShopWords.fromJson(
  jsonEncode({
    'version': 1,
    'strong': {
      'food': ['KULFI', 'FAMILY RESTAURANT'],
    },
    'weak': {
      'groceries': ['PROVISION'],
    },
    'names': ['RAMESH', 'MOHAN'],
  }),
);

LearnSample _s(String key, String name, String category) =>
    LearnSample(payeeKey: key, cleanedName: name, category: category);

ClassResult _classify(
  String name, {
  Map<String, String> learned = const {},
  Map<String, String> customNames = const {},
  String? userCategory,
  String? ruleCategory,
  Direction direction = Direction.debit,
  LedgerClass ingestClass = LedgerClass.spend,
}) => classify(
  ClassInput(
    id: 1,
    amount: Paise(10000),
    direction: direction,
    ingestClass: ingestClass,
    occurredAt: DateTime.utc(2026, 12, 11, 6),
    counterparty: name,
    userCategory: userCategory,
    ruleCategory: ruleCategory,
  ),
  words: _words,
  learned: learned,
  customNames: customNames,
);

void main() {
  group('learnWords', () {
    test('two payees with a word in one category teach it', () {
      final m = learnWords([
        _s('a', 'ZORBLATT ONE', 'food'),
        _s('b', 'ZORBLATT TWO', 'food'),
      ], _words);
      expect(m['ZORBLATT'], 'food');
    });

    test('one payee, however many payments, teaches nothing', () {
      final m = learnWords([
        _s('a', 'ZORBLATT', 'food'),
        _s('a', 'ZORBLATT', 'food'),
      ], _words);
      expect(m, isEmpty);
    });

    test('a payee in another category removes the word', () {
      final m = learnWords([
        _s('a', 'ZORBLATT ONE', 'food'),
        _s('b', 'ZORBLATT TWO', 'food'),
        _s('c', 'ZORBLATT THREE', 'health'),
      ], _words);
      expect(m.containsKey('ZORBLATT'), isFalse);
    });

    test('correcting one of two payees stops the learning', () {
      final m = learnWords([
        _s('a', 'ZORBLATT ONE', 'food'),
        _s('b', 'ZORBLATT TWO', 'health'),
      ], _words);
      expect(m.containsKey('ZORBLATT'), isFalse);
    });

    test('short words, names, stop words and weak words are skipped', () {
      final m = learnWords([
        for (final (i, w) in [
          'RAM',
          'RAMESH',
          'MOHAN',
          'STORE',
          'PROVISION',
        ].indexed) ...[
          _s('a$i', 'X$w $w', 'food'),
          _s('b$i', 'Y$w $w', 'food'),
        ],
      ], _words);
      expect(m.keys, isNot(contains('RAM')));
      expect(m.keys, isNot(contains('RAMESH')));
      expect(m.keys, isNot(contains('MOHAN')));
      expect(m.keys, isNot(contains('STORE')));
      expect(m.keys, isNot(contains('PROVISION')));
    });

    test('a stop word is skipped', () {
      final m = learnWords([
        _s('a', 'PAYTM ONE', 'food'),
        _s('b', 'PAYTM TWO', 'food'),
      ], _words);
      expect(m.keys, isNot(contains('PAYTM')));
    });
  });

  group('customNameWords', () {
    test('maps usable name words to the category id', () {
      final m = customNameWords([
        (id: 'custom:1', name: 'Pet Grooming!'),
        (id: 'custom:2', name: 'Kulfi Mohan'),
      ], _words);
      expect(m['GROOMING'], 'custom:1');
      expect(m.keys, isNot(contains('PET')));
      expect(m.keys, containsAll(['KULFI']));
      expect(m.keys, isNot(contains('MOHAN')));
    });

    test('a weak shop word still matches a custom name', () {
      final m = customNameWords([
        (id: 'custom:1', name: 'Provision Fund'),
      ], _words);
      expect(m['PROVISION'], 'custom:1');
      expect(
        learnWords([
          _s('a', 'PROVISION ONE', 'food'),
          _s('b', 'PROVISION TWO', 'food'),
        ], _words),
        isEmpty,
      );
    });

    test('a word two categories share points nowhere', () {
      final m = customNameWords([
        (id: 'custom:1', name: 'Garden Tools'),
        (id: 'custom:2', name: 'Garden Party'),
      ], _words);
      expect(m.keys, isNot(contains('GARDEN')));
      expect(m['TOOLS'], 'custom:1');
      expect(m['PARTY'], 'custom:2');
    });

    test('a repeated word inside one name still counts once', () {
      final m = customNameWords([
        (id: 'custom:1', name: 'Garden Garden'),
      ], _words);
      expect(m['GARDEN'], 'custom:1');
    });
  });

  group('longestWordCategory', () {
    test('the longest word wins', () {
      expect(
        longestWordCategory(
          ['ABCD', 'ABCDEF'],
          {'ABCD': 'food', 'ABCDEF': 'health'},
        ),
        'health',
      );
    });

    test('an exact tie between categories gives null', () {
      expect(
        longestWordCategory(
          ['ABCD', 'EFGH'],
          {'ABCD': 'food', 'EFGH': 'health'},
        ),
        isNull,
      );
    });

    test('a tie inside one category is fine', () {
      expect(
        longestWordCategory(['ABCD', 'EFGH'], {'ABCD': 'food', 'EFGH': 'food'}),
        'food',
      );
    });

    test('a longer word after a tie clears it', () {
      expect(
        longestWordCategory(
          ['ABCD', 'EFGH', 'IJKLM'],
          {'ABCD': 'food', 'EFGH': 'health', 'IJKLM': 'fuel'},
        ),
        'fuel',
      );
    });

    test('a shorter word after the winner is ignored', () {
      expect(
        longestWordCategory(
          ['IJKLM', 'ABCD'],
          {'ABCD': 'food', 'IJKLM': 'fuel'},
        ),
        'fuel',
      );
    });

    test('no match or an empty table gives null', () {
      expect(longestWordCategory(['ABCD'], {'EFGH': 'food'}), isNull);
      expect(longestWordCategory(['ABCD'], const {}), isNull);
    });
  });

  group('classify levels 7 to 9', () {
    const learned = {'ZORBLATT': 'food'};
    const custom = {'GROOMING': 'custom:1'};

    test('a learned word sorts as learned', () {
      final r = _classify('ZORBLATT CAFE', learned: learned);
      expect((r.category, r.source), ('food', CategorySource.learned));
    });

    test('learned beats custom name and strong shop word', () {
      final r = _classify(
        'ZORBLATT GROOMING KULFI',
        learned: learned,
        customNames: custom,
      );
      expect(r.source, CategorySource.learned);
    });

    test('a custom name word beats a strong shop word', () {
      final r = _classify('GROOMING KULFI', customNames: custom);
      expect((r.category, r.source), ('custom:1', CategorySource.keyword));
    });

    test('a strong phrase beats one word of a custom name', () {
      final r = _classify(
        'FAMILY RESTAURANT',
        customNames: {'FAMILY': 'custom:1'},
      );
      expect((r.category, r.source), ('food', CategorySource.keyword));
      final single = _classify(
        'FAMILY CAFE',
        customNames: {'FAMILY': 'custom:1'},
      );
      expect(single.category, 'custom:1');
    });

    test('a strong shop word still sorts', () {
      final r = _classify('RAJU KULFI');
      expect((r.category, r.source), ('food', CategorySource.keyword));
    });

    test('a tie in learned falls through to the next level', () {
      final r = _classify(
        'ABCD EFGH KULFI',
        learned: {'ABCD': 'health', 'EFGH': 'fuel'},
      );
      expect((r.category, r.source), ('food', CategorySource.keyword));
    });

    test('a person is never a shop', () {
      expect(_classify('RAMESH KUMAR').source, CategorySource.none);
    });

    test('a user category or rule is never changed', () {
      final user = _classify(
        'ZORBLATT',
        learned: learned,
        userCategory: 'rent',
      );
      expect((user.category, user.source), ('rent', CategorySource.userTxn));
      final rule = _classify(
        'ZORBLATT',
        learned: learned,
        ruleCategory: 'rent',
      );
      expect((rule.category, rule.source), ('rent', CategorySource.userRule));
    });

    test('a credit is never learned', () {
      final r = _classify(
        'ZORBLATT',
        learned: learned,
        customNames: custom,
        direction: Direction.credit,
        ingestClass: LedgerClass.income,
      );
      expect(r.source, CategorySource.none);
    });

    test('a payment with no payee name stays unsorted', () {
      final r = classify(
        ClassInput(
          id: 1,
          amount: Paise(100),
          direction: Direction.debit,
          ingestClass: LedgerClass.spend,
          occurredAt: DateTime.utc(2026, 12, 11),
        ),
        words: _words,
        learned: learned,
      );
      expect(r.source, CategorySource.none);
    });
  });
}
