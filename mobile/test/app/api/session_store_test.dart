import 'dart:convert';

import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/key_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_key_store.dart';

class _BrokenKeyStore implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('keystore');

  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('keystore');
}

class _FlakyRead extends MemoryKeyStore {
  bool broken = true;

  @override
  Future<List<int>?> read(String name) =>
      broken ? throw StateError('keystore') : super.read(name);
}

class _NoWrite extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('keystore');
}

void main() {
  group('SessionStore', () {
    test('round trips and clears', () async {
      final store = SessionStore(MemoryKeyStore());
      expect(await store.read(), isNull);
      await store.write(oldOne);
      final s = (await store.read())!;
      expect((s.accessToken, s.refreshToken), ('secretA', 'secretR'));
      await store.clear();
      expect(await store.read(), isNull);
    });

    test('unreadable data is signed out; a failing key store throws', () async {
      final keys = MemoryKeyStore()..values['session'] = utf8.encode('{nope');
      expect(await SessionStore(keys).read(), isNull);
      final broken = SessionStore(_BrokenKeyStore());
      await expectLater(broken.read(), throwsStateError);
      await broken.clear();
    });

    test('the text form hides the tokens', () {
      expect(oldOne.toString(), isNot(contains('secret')));
    });
  });

  group('DeviceId', () {
    test('is made once, kept and reused', () async {
      final keys = MemoryKeyStore();
      final id = await DeviceId(keys).get();
      expect(id, isNotEmpty);
      expect(await DeviceId(keys).get(), id);
      final same = DeviceId(MemoryKeyStore());
      expect(await same.get(), await same.get());
    });

    test('concurrent first calls agree on one id', () async {
      final d = DeviceId(MemoryKeyStore());
      final ids = await Future.wait([d.get(), d.get()]);
      expect(ids[0], ids[1]);
    });

    test('a failed read throws and keeps the stored id', () async {
      final keys = _FlakyRead()..values['device_id'] = utf8.encode('kept');
      final device = DeviceId(keys);
      await expectLater(device.get(), throwsStateError);
      expect(keys.values['device_id'], utf8.encode('kept'));
      keys.broken = false;
      expect(await device.get(), 'kept');
    });

    test('a failed write still gives an id', () async {
      expect(await DeviceId(_NoWrite()).get(), isNotEmpty);
    });
  });
}

const oldOne = Session(accessToken: 'secretA', refreshToken: 'secretR');
