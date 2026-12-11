import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:fincy_engine/src/reconcile/payee.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final merchants = MerchantDirectory.fromJson(merchantsJson());
  bool conflict(String? n1, String? u1, String? n2, String? u2) =>
      payeesConflict((name: n1, upi: u1), (name: n2, upi: u2), merchants);

  test('two different directory merchants conflict', () {
    expect(conflict('ZOMATO', null, 'SWIGGY', null), isTrue);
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
  });
}
