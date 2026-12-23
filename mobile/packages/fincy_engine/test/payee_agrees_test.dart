import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:fincy_engine/src/classify/shop_words.dart';
import 'package:fincy_engine/src/reconcile/payee.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Whether two messages name one payee: the words that say what a shop sells
/// prove nothing.
void main() {
  final book = PayeeBook(
    MerchantDirectory.fromJson(merchantsJson()),
    ShopWords.fromJson(shopWordsJson()),
  );
  bool? agrees(String a, String b) => book.agrees(
    book.resolve((name: a, upi: null)),
    book.resolve((name: b, upi: null)),
  );

  for (final (a, b, same) in [
    ('Sharma Medicals', 'Gupta Medicals', false),
    ('Sharma Tea Stall', 'Verma Tea Stall', false),
    ('Sharma General Store', 'Gupta General Store', false),
    ('Lakdawala Traders Pvt Ltd', 'Wangmo Traders Pvt Ltd', false),
    ('Sharma Medicals', 'SHARMA MEDICAL STORE', true),
    ('Sharma Tea Stall', 'SHARMA', true),
    ('Asha Rao', 'ASHA R', true),
    ('Medicals', 'Gupta Medicals', true),
    ('General Store', 'GENERAL STORE', true),
  ]) {
    test('$a and $b: ${same ? 'one payee' : 'two payees'}', () {
      expect(agrees(a, b), same);
      expect(agrees(b, a), same);
    });
  }
}
