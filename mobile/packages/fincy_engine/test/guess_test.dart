import 'package:fincy_engine/src/classify/classifier.dart';
import 'package:fincy_engine/src/classify/guess.dart';
import 'package:fincy_engine/src/rules/rules.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final words = loadShopWords();
  group('shop words', () {
    test('kirana store names the longest strong entry', () {
      final g = guessCategory(words: words, counterparty: 'RAJU KIRANA STORE');
      expect(g.category, 'groceries');
      expect(g.reason, GuessReason.shopWord);
      expect(g.word, 'Kirana Store');
    });

    const cases = {
      'Gupta Cafe': ('food', 'Cafe'),
      'Shree Chemist': ('health', 'Chemist'),
      'Bharat Petrol': ('fuel', 'Petrol'),
      'Sai Enterprises': ('shopping', 'Enterprises'),
      'Style Salon': ('personal_care', 'Salon'),
      'Anil Auto': ('transport', 'Auto'),
    };
    cases.forEach((name, expected) {
      test(name, () {
        final g = guessCategory(words: words, counterparty: name);
        expect(g.category, expected.$1);
        expect(g.reason, GuessReason.shopWord);
        expect(g.word, expected.$2);
      });
    });

    test('a shop word beats the person shape', () {
      final g = guessCategory(
        words: words,
        counterparty: 'Rahul Kumar Store Delhi',
      );
      expect(g.reason, GuessReason.shopWord);
      expect(g.category, 'groceries');
    });
  });

  group('person', () {
    test('two words', () {
      final g = guessCategory(words: words, counterparty: 'Rahul Kumar');
      expect(g.category, 'personal_transfer');
      expect(g.reason, GuessReason.person);
      expect(g.word, isNull);
    });

    test('three words', () {
      expect(
        guessCategory(
          words: words,
          counterparty: 'Mohit Kumar Sharma',
        ).category,
        'personal_transfer',
      );
    });

    test('phone-number UPI id with no name', () {
      final g = guessCategory(words: words, upiId: '9876543210@ybl');
      expect(g.category, 'personal_transfer');
      expect(g.reason, GuessReason.person);
    });

    test('a UPI id that is not a phone number gives none', () {
      expect(
        guessCategory(words: words, upiId: 'rahul.k@okaxis').reason,
        GuessReason.none,
      );
    });
  });

  group('none', () {
    test('a handle used as the name', () {
      final g = guessCategory(words: words, counterparty: 'Q839201@ybl');
      expect(g.reason, GuessReason.none);
      expect(g.category, isNull);
    });

    test(
      'one word',
      () => expect(
        guessCategory(words: words, counterparty: 'X').reason,
        GuessReason.none,
      ),
    );

    test('four words', () {
      expect(
        guessCategory(
          words: words,
          counterparty: 'Rahul Kumar Singh Verma',
        ).reason,
        GuessReason.none,
      );
    });

    test('nothing', () {
      expect(guessCategory(words: words).reason, GuessReason.none);
    });
  });

  group('rule key parity', () {
    test('rule key matches question key', () {
      const upi = 'Rahul.K@okSBI ';
      const name = 'Rahul  Kumar';
      final key = normalizeRulePattern(
        payeeKeyOf(upiId: upi, counterparty: name)!,
      );
      expect(key, 'rahul.k@oksbi');
      // The resolver looks up the UPI id first, so a rule on the key wins.
      final byUpi = RuleResolver([
        CategoryRule(pattern: key, category: 'food', source: 'you'),
      ]);
      expect(byUpi.ruleCategoryOf(upiId: upi, counterparty: name), 'food');
    });

    test('a rule on the normalised name matches a row with only the name', () {
      final key = normalizeRulePattern(
        payeeKeyOf(counterparty: 'Rahul  Kumar')!,
      );
      final resolver = RuleResolver([
        CategoryRule(pattern: key, category: 'food', source: 'you'),
      ]);
      expect(resolver.ruleCategoryOf(counterparty: 'RAHUL KUMAR'), 'food');
    });
  });
}
