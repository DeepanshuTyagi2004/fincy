import 'package:fincy/app/key_store.dart';
import 'package:fincy/features/splits/pending_settle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_key_store.dart';

class _Broken implements KeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('keystore');

  @override
  Future<void> write(String name, List<int> value) =>
      throw StateError('keystore');
}

void main() {
  test('write, read with a group, clear', () async {
    final store = PendingSettleStore(MemoryKeyStore());
    expect(await store.read(), isNull);
    await store.write(
      const PendingSettle(
        personId: 'p',
        name: 'Priya',
        paise: 100,
        groupId: 'g',
      ),
    );
    final got = await store.read();
    expect(
      (got?.personId, got?.name, got?.paise, got?.groupId),
      ('p', 'Priya', 100, 'g'),
    );
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('a broken key store never throws', () async {
    final store = PendingSettleStore(_Broken());
    expect(await store.read(), isNull);
    await store.write(const PendingSettle(personId: 'p', name: 'n', paise: 1));
    await store.clear();
  });

  test('a corrupt value reads as none', () async {
    final keys = MemoryKeyStore();
    await keys.write('pending_settle', [123, 125, 0]);
    expect(await PendingSettleStore(keys).read(), isNull);
  });
}
