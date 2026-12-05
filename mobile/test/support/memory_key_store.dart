import 'package:fincy/app/key_store.dart';

/// Platform-boundary fake for the secure storage plugin.
class MemoryKeyStore implements KeyStore {
  final Map<String, List<int>> values = {};

  @override
  Future<List<int>?> read(String name) async => values[name];

  @override
  Future<void> write(String name, List<int> value) async =>
      values[name] = List<int>.of(value);
}
