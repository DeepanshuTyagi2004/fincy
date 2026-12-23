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
    ('New Bombay Bakery', 'New Delhi Salon', false),
    ('Shree Ganesh Sweets', 'Shree Sai Pharmacy', false),
    ('Sri The Sharma', 'Sri The Gupta', false),
    ('Ram Tea Stall', 'Ramesh Medicals', false),
    ('Anand Stores', 'Sadanand Stores', false),
    ('Lakshmi Traders', 'LAXMI TRADERS', true),
    ('Rames Kumar', 'RAMESH', true),
  ]) {
    test('$a and $b: ${same ? 'one payee' : 'two payees'}', () {
      expect(agrees(a, b), same);
      expect(agrees(b, a), same);
    });
  }

  for (final (a, b, same) in [
    ('Swiggy', 'Zomato', false),
    ('Swiggy', 'SWIGGY INSTAMART', true),
    ('Swiggy', 'SWIGGY LIMITED', true),
  ]) {
    test('the shops $a and $b: ${same ? 'one payee' : 'two payees'}', () {
      expect(agrees(a, b), same);
      expect(agrees(b, a), same);
    });
  }

  test('two UPI ids are one payee only when they are the same', () {
    expect(agrees('asha.rao@okaxis', 'Asha.Rao@okaxis'), isTrue);
    expect(agrees('asha.rao@okaxis', 'asha.rao@ybl'), isFalse);
  });
}
