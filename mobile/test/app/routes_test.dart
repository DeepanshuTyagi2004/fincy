import 'package:fincy/app/routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('justPaidOf puts the question key in q', () {
    expect(Routes.justPaidOf('txn:12'), '/just-paid?q=txn%3A12');
  });

  test('justPaidOf encodes the key so it round-trips', () {
    const key = 'pay&ee #1=a b/é';
    final uri = Uri.parse(Routes.justPaidOf(key));
    expect(uri.path, Routes.justPaid);
    expect(uri.queryParameters['q'], key);
  });
}
