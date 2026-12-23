import 'dart:convert';

import 'package:fincy_engine/src/classify/classifier.dart';
import 'package:fincy_engine/src/classify/guess.dart';
import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:fincy_engine/src/classify/shop_words.dart';
import 'package:fincy_engine/src/domain/money.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:test/test.dart';

import 'support.dart';

String _lib({
  Object? version = 1,
  Object? strong = const <String, Object?>{},
  Object? weak = const <String, Object?>{},
  Object? names = const <String>[],
}) => jsonEncode({
  'version': version,
  'strong': strong,
  'weak': weak,
  'names': names,
});

ClassResult _sort(String name, ShopWords words) => classify(
  ClassInput(
    id: 1,
    amount: Paise(10000),
    direction: Direction.debit,
    ingestClass: LedgerClass.spend,
    occurredAt: DateTime.utc(2026, 12, 11, 6),
    counterparty: name,
  ),
  words: words,
);

void main() {
  final words = loadShopWords();

  group('loader', () {
    test('accepts a valid file', () {
      final w = ShopWords.fromJson(
        _lib(
          strong: {
            'food': ['KULFI', 'SWEET SHOP'],
          },
          weak: {
            'groceries': ['STORE'],
          },
          names: ['RAMESH'],
        ),
      );
      expect(w.strongCategory('RAJU KULFI'), 'food');
      expect(w.isName('RAMESH'), isTrue);
      expect(w.names, {'RAMESH'});
      expect(w.isWeak('STORE'), isTrue);
      expect(w.isWeak('KULFI'), isFalse);
    });

    test('a strong word that is also a name is refused', () {
      expect(
        () => ShopWords.fromJson(
          _lib(
            strong: {
              'food': ['KULFI'],
            },
            names: ['KULFI'],
          ),
        ),
        throwsFormatException,
      );
    });

    test('a strong phrase may contain a name, a weak word may be one', () {
      final w = ShopWords.fromJson(
        _lib(
          strong: {
            'food': ['RAMESH SWEETS'],
          },
          names: ['RAMESH'],
        ),
      );
      expect(w.strongCategory('RAMESH SWEETS'), 'food');
      expect(w.strongWordCount('RAMESH SWEETS'), 2);
      expect(w.strongWordCount('RAJU'), 0);
    });

    test('isWeak and isName look at words, not categories', () {
      final w = ShopWords.fromJson(
        _lib(
          strong: {
            'food': ['KULFI'],
          },
          weak: {
            'groceries': ['DAIRY SHOP'],
          },
          names: ['RAMESH'],
        ),
      );
      expect(w.isWeak('DAIRY'), isTrue);
      expect(w.isWeak('SHOP'), isTrue);
      expect(w.isWeak('KULFI'), isFalse);
      expect(w.isName('RAMESH'), isTrue);
      expect(w.isName('KULFI'), isFalse);
      expect(ShopWords.empty.isWeak('STORE'), isFalse);
      expect(ShopWords.empty.isName('RAMESH'), isFalse);
    });

    test('a raw mixed-case name matches', () {
      expect(words.strongCategory('Om Medical Store'), 'health');
    });

    test('empty has no entries', () {
      expect(ShopWords.empty.strongCategory('MEDICAL'), isNull);
      expect(ShopWords.empty.weakOrStrongGuess('STORE'), isNull);
      expect(ShopWords.empty.weakOrStrongGuess(''), isNull);
    });

    test('rejects every violation', () {
      final bad = <String>[
        'nope',
        '[]',
        '{}',
        _lib(version: 2),
        _lib(version: null),
        _lib(strong: []),
        _lib(weak: 'x'),
        _lib(names: 'x'),
        _lib(names: [1]),
        _lib(names: ['ram']),
        _lib(
          strong: {
            'unknown': ['DOG'],
          },
        ),
        _lib(
          weak: {
            'unknown': ['DOG'],
          },
        ),
        _lib(strong: {'food': 'KULFI'}),
        _lib(
          strong: {
            'food': [1],
          },
        ),
        _lib(
          strong: {
            'food': ['kulfi'],
          },
        ),
        _lib(
          strong: {
            'food': ['KULFI  SHOP'],
          },
        ),
        _lib(
          strong: {
            'food': [' KULFI'],
          },
        ),
        _lib(
          strong: {
            'food': ['KULFI2'],
          },
        ),
        _lib(
          strong: {
            'food': [''],
          },
        ),
        _lib(
          strong: {
            'food': ['KULFI', 'KULFI'],
          },
        ),
        _lib(
          strong: {
            'food': ['KULFI'],
            'groceries': ['KULFI'],
          },
        ),
        _lib(
          strong: {
            'food': ['KULFI'],
          },
          weak: {
            'groceries': ['KULFI'],
          },
        ),
      ];
      for (final json in bad) {
        expect(() => ShopWords.fromJson(json), throwsFormatException);
      }
    });

    test('the bundled file loads', () {
      expect(
        ShopWords.fromJson(shopWordsJson()).strongCategory('MART'),
        isNotNull,
      );
    });
  });

  group('matching', () {
    final w = ShopWords.fromJson(
      _lib(
        strong: {
          'food': ['SWEET', 'SWEET SHOP', 'KULFI'],
          'groceries': ['GENERAL STORE', 'MART'],
          'health': ['MEDICAL', 'CARE'],
          'fuel': ['FILLING'],
        },
        weak: {
          'groceries': ['STORE', 'DAIRY SHOP'],
          'food': ['SHOP'],
        },
      ),
    );

    test('a phrase matches only as whole words', () {
      expect(w.strongCategory('SHARMA GENERAL STORE'), 'groceries');
      expect(w.strongCategory('GENERAL RAJU STORE'), isNull);
      expect(w.strongCategory('GENERALSTORE'), isNull);
      expect(w.strongCategory('XSWEET SHOPX'), isNull);
    });

    test('longest entry wins, in words then letters', () {
      expect(w.strongCategory('RAJU SWEET SHOP'), 'food');
      expect(w.strongCategory('GENERAL STORE SWEET'), 'groceries');
      expect(w.strongCategory('MART KULFI'), 'food');
    });

    test('an exact tie between categories gives null', () {
      expect(w.strongCategory('MEDICAL FILLING'), isNull);
      expect(w.strongCategory('MART CARE'), isNull);
    });

    test('a tie inside one category still sorts', () {
      expect(w.strongCategory('SWEET KULFI'), 'food');
    });

    test('the guess names the matched entry in title case', () {
      expect(
        w.weakOrStrongGuess('SHARMA GENERAL STORE')?.word,
        'General Store',
      );
      expect(
        w.weakOrStrongGuess('SHARMA GENERAL STORE')?.category,
        'groceries',
      );
      expect(w.weakOrStrongGuess('RAJU STORE')?.word, 'Store');
    });

    test('the guess names the longest strong entry', () {
      expect(w.weakOrStrongGuess('RAJU SWEET SHOP')?.word, 'Sweet Shop');
    });

    test('a weak guess prefers more words, then file order', () {
      expect(w.weakOrStrongGuess('RAJU DAIRY SHOP')?.category, 'groceries');
      expect(w.weakOrStrongGuess('RAJU SHOP STORE')?.word, 'Store');
      expect(w.weakOrStrongGuess('RAJU')?.category, isNull);
    });

    test('a tied strong falls back to the weak guess', () {
      expect(w.weakOrStrongGuess('MEDICAL FILLING STORE')?.word, 'Store');
    });

    test('a person is not a shop', () {
      expect(words.strongCategory('RAMESH KUMAR'), isNull);
      expect(words.weakOrStrongGuess('RAMESH KUMAR'), isNull);
    });
  });

  group('classify', () {
    test('strong beats weak', () {
      final r = _sort('KUMAR MEDICAL STORE', words);
      expect(r.category, 'health');
      expect(r.source, CategorySource.keyword);
    });

    test('a weak word alone does not sort', () {
      final r = _sort('RAJU STORE', words);
      expect(r.source, CategorySource.none);
      expect(r.category, 'other');
    });

    test('a tied strong falls through to other', () {
      final w = ShopWords.fromJson(
        _lib(
          strong: {
            'food': ['PUMPS'],
            'health': ['CARES'],
          },
        ),
      );
      expect(_sort('PUMPS CARES', w).source, CategorySource.none);
    });
  });

  // Every word the hard-coded lists had before the library, with the result
  // the old code gave.
  group('today behaviour is kept', () {
    const strong = {
      'health': ['MEDICAL', 'CHEMIST', 'PHARMA', 'PHARMACY', 'PHARMACEUTICALS'],
      'fuel': ['PETROL', 'FUEL', 'FUELS', 'FILLING'],
      'food': ['HOTEL', 'CAFE', 'DHABA', 'RESTAURANT', 'FOODS'],
      'groceries': ['KIRANA', 'VEGETABLE', 'VEGETABLES', 'MART'],
    };
    strong.forEach((category, list) {
      for (final word in list) {
        test('strong $word', () {
          expect(keywordCategory('RAJU $word SHOP', words), category);
          expect(keywordCategory(word, words), category);
        });
      }
    });

    // The full library made these strong: they sort on their own now.
    const nowStrong = {
      'food': ['SWEETS', 'BAKERY', 'TIFFIN'],
      'health': ['CLINIC', 'HOSPITAL', 'DENTAL'],
      'shopping': ['GARMENTS', 'ELECTRONICS'],
    };
    nowStrong.forEach((category, list) {
      for (final word in list) {
        test('$word is strong in the full library', () {
          expect(keywordCategory('RAJU $word', words), category);
        });
      }
    });

    test('GENERAL STORE and PHARMACEUTICAL', () {
      expect(keywordCategory('RAJU GENERAL STORE', words), 'groceries');
      expect(keywordCategory('RAJU GENERAL', words), isNull);
      expect(keywordCategory('RAJU PHARMACEUTICAL', words), 'health');
    });

    const weak = {
      'groceries': ['STORE', 'GENERAL', 'PROVISION'],
      'shopping': ['TRADERS', 'ENTERPRISES', 'FASHION', 'MOBILE'],
      'other': ['CONSULTANCY', 'ADVOCATE'],
      'personal_care': ['PARLOUR', 'SALON', 'BARBER'],
      'household_help': ['LAUNDRY', 'MAID'],
      'donations': ['TEMPLE'],
      'home_care': ['ELECTRICIAN'],
      'transport': ['AUTO', 'CAB', 'TRAVELS'],
    };
    weak.forEach((category, list) {
      for (final word in list) {
        test('weak $word guesses only', () {
          expect(keywordCategory('RAJU $word', words), isNull);
          final g = guessCategory(counterparty: 'Raju $word', words: words);
          expect(g.category, category);
          expect(g.reason, GuessReason.shopWord);
          expect(g.word, word[0] + word.substring(1).toLowerCase());
        });
      }
    });

    test('strong words also guess', () {
      for (final entry in strong.entries) {
        for (final word in entry.value) {
          final g = guessCategory(counterparty: 'Raju $word', words: words);
          expect(g.category, entry.key, reason: word);
        }
      }
    });
  });

  group('a category word glued into a brand name', () {
    final glued = ShopWords.fromJson(
      _lib(
        strong: {
          'food': ['PIZZA', 'CHAI', 'BURGERS'],
          'rent': ['RENT'],
        },
        weak: {
          'food': ['FOOD'],
          'groceries': ['STORE'],
        },
        names: ['CHAITANYA'],
      ),
    );

    test('is a guess, never a sort', () {
      expect(glued.weakOrStrongGuess('FOODCODE'), (
        category: 'food',
        word: 'Food',
      ));
      expect(glued.weakOrStrongGuess('PIZZAHUB'), (
        category: 'food',
        word: 'Pizza',
      ));
      expect(glued.weakOrStrongGuess('GOODFOOD')?.category, 'food');
      expect(glued.strongCategory('FOODCODE'), isNull);
      expect(_sort('FOODCODE', glued).source, CategorySource.none);
    });

    test('the longest glued word wins', () {
      expect(glued.weakOrStrongGuess('BURGERSINGH')?.word, 'Burgers');
    });

    test('needs 3 more letters, a safe stem and no given name', () {
      // Too few letters left over.
      expect(glued.weakOrStrongGuess('PIZZAS'), isNull);
      // A stem that starts too many unrelated words.
      expect(glued.weakOrStrongGuess('RENTOKIL'), isNull);
      // Weak words other than FOOD are not read inside a word.
      expect(glued.weakOrStrongGuess('STOREYS'), isNull);
      expect(glued.weakOrStrongGuess('CHAITANYA'), isNull);
    });

    test('the bundled library guesses FOODCODE as food', () {
      expect(words.weakOrStrongGuess('FOODCODE')?.category, 'food');
      expect(words.weakOrStrongGuess('RENTOKIL'), isNull);
    });
  });

  test('broad words do not sort a payment on their own (#75)', () {
    final words = loadShopWords();
    for (final payee in [
      'ACME POWERHOUSE',
      'ACME HOSPITALITY CARE',
      'ACME SOFTWARE',
      'ACME SOFTWARES',
    ]) {
      expect(words.strongCategory(payee), isNull, reason: payee);
    }
  });
}
