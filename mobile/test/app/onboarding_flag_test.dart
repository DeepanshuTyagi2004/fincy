import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';

class ThrowingKeyStore implements KeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('keystore down');

  @override
  Future<void> write(String name, List<int> value) =>
      throw StateError('keystore down');
}

void main() {
  test('the flag round-trips', () async {
    final keys = MemoryKeyStore();
    expect(await readOnboarded(keys), isFalse);
    await markOnboarded(keys);
    expect(await readOnboarded(keys), isTrue);
  });

  test('a failing read counts as not onboarded', () async {
    expect(await readOnboarded(ThrowingKeyStore()), isFalse);
  });

  test('a failing write is dropped without throwing', () async {
    await markOnboarded(ThrowingKeyStore());
  });
}
