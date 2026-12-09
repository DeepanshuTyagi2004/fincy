import 'dart:convert';

import 'package:fincy/app/engine_user_name.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/user_name.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

class _Name extends Notifier<String> {
  @override
  String build() => '';

  void rename(String next) => state = next;
}

void main() {
  late FincyEngine engine;
  late MemoryKeyStore keys;

  setUp(() async {
    engine = await openMemoryEngine();
    keys = MemoryKeyStore();
  });
  tearDown(() => engine.close());

  ProviderContainer open(NotifierProvider<_Name, String> name) {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        userNameProvider.overrideWith((ref) => ref.watch(name)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(engineUserNameProvider, (_, _) {});
    return c;
  }

  String? saved() {
    final bytes = keys.values[savedUserNameKey];
    return bytes == null ? null : utf8.decode(bytes);
  }

  test('a known name is saved for the next open', () async {
    final name = NotifierProvider<_Name, String>(_Name.new);
    final c = open(name);
    await pumpEventQueue();
    expect(saved(), isNull);
    c.read(name.notifier).rename('Asha Rao');
    await pumpEventQueue();
    expect(saved(), 'Asha Rao');
  });

  test('an empty name does not erase the saved one', () async {
    await saveUserName(keys, 'Asha Rao');
    final name = NotifierProvider<_Name, String>(_Name.new);
    open(name);
    await pumpEventQueue();
    expect(saved(), 'Asha Rao');
  });

  test('a store that cannot save is not an unhandled error', () async {
    keys = _FailingKeys();
    final name = NotifierProvider<_Name, String>(_Name.new);
    final c = open(name);
    c.read(name.notifier).rename('Asha Rao');
    // The failed save is swallowed; an escape would fail this test.
    await pumpEventQueue();
  });
}

class _FailingKeys extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('locked');
}
