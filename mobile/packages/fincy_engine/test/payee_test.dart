import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:fincy_engine/src/reconcile/payee.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final book = PayeeBook(
    MerchantDirectory.fromJson(merchantsJson()),
    loadShopWords(),
  );
  bool conflict(
    String? n1,
    String? u1,
    String? n2,
    String? u2, {
    bool people = true,
  }) => book.conflict(
    book.resolve((name: n1, upi: u1)),
    book.resolve((name: n2, upi: u2)),
    people: people,
  );

  test('two different directory merchants conflict', () {
    expect(conflict('ZOMATO', null, 'SWIGGY', null), isTrue);
  });

  test('sibling merchants of one family do not conflict', () {
    expect(conflict('Swiggy Instamart', null, 'SWIGGY', null), isFalse);
  });

  test('one merchant under two spellings does not', () {
    expect(conflict('SWIGGY LIMITED', null, 'Swiggy', null), isFalse);
  });

  test('two different UPI ids conflict, whatever the case or spacing', () {
    expect(conflict(null, 'a@ybl', null, 'b@ybl'), isTrue);
    expect(conflict(null, 'A@ybl', null, ' a@YBL '), isFalse);
  });

  test('two person names with different first names conflict', () {
    expect(conflict('RAVI', null, 'SURESH', null), isTrue);
    expect(conflict('Dr Ravi Kumar', null, 'Mr Ravi', null), isFalse);
  });

  test('a name inside the other side\'s UPI handle is no conflict', () {
    expect(conflict('Ravi', null, null, 'ravi.k@okbank'), isFalse);
    expect(conflict('Ravi', null, 'Suresh', 'ravi.k@okbank'), isFalse);
  });

  test('cannot tell is no conflict', () {
    expect(conflict(null, null, 'RAVI', null), isFalse);
    expect(conflict('BUNDL TECHNOLOGIES', null, 'Swiggy', null), isFalse);
    expect(conflict('BUNDL TECHNOLOGIES', null, 'Acme Pvt Ltd', null), isFalse);
    expect(conflict('SWIGGY', null, 'RAVI', null), isFalse);
    expect(conflict('Ravi99', null, 'Suresh', null), isFalse);
    expect(conflict('Swigy', null, 'Zomatoo', null), isFalse);
    expect(conflict('SHARMAJI', null, 'Sharma Ji Stores', null), isFalse);
    expect(conflict('Ravi Stores', null, 'Suresh', null), isFalse);
  });

  test(
    'an intermediary (wallet, app store, bill pay, CRED) never conflicts',
    () {
      expect(conflict('AMAZON PAY INDIA', null, 'Airtel', null), isFalse);
      expect(conflict(null, 'amazonpaybills@apl', 'Airtel', null), isFalse);
      expect(conflict('GOOGLE PLAY', null, 'Netflix', null), isFalse);
      expect(conflict('CRED CLUB', null, 'HDFC Credit Card', null), isFalse);
      expect(conflict('Freecharge', null, 'Zomato', null), isFalse);
      expect(conflict('Amazon', null, 'Zomato', null), isTrue);
    },
  );

  test('a merchant family shares a root', () {
    expect(conflict(null, 'swiggy@icici', 'Instamart', null), isFalse);
    expect(conflict('District', null, 'Zomato', null), isFalse);
    expect(conflict('Blinkit', null, 'Zomato Hyperpure', null), isFalse);
    expect(conflict('Zomato', null, 'Swiggy', null), isTrue);
    expect(conflict('Youtube Music', null, 'Google One', null), isFalse);
  });

  test('one person under another word order or spelling is no conflict', () {
    expect(conflict('SHARMA RAHUL', null, 'Rahul Sharma', null), isFalse);
    expect(conflict('KUMAR RAVI', null, 'Ravi Kumar', null), isFalse);
    expect(conflict('MOHD ARIF', null, 'Mohammed Arif', null), isFalse);
    expect(conflict('MD ARIF', null, 'Mohammad Arif', null), isFalse);
    expect(conflict('RAVI KUMAR', null, 'SURESH SINGH', null), isTrue);
    expect(
      conflict('Ravi Kumar', null, 'Suresh Singh', 'ravi@okbank'),
      isFalse,
    );
  });

  test('the person rule can be switched off', () {
    expect(conflict('RAVI', null, 'SURESH', null, people: false), isFalse);
    expect(conflict('a@ybl', null, null, null, people: false), isFalse);
    expect(conflict(null, 'a@ybl', null, 'b@ybl', people: false), isTrue);
  });
}
