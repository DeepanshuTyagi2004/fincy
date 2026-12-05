import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the database key and the fingerprint key live. The platform
/// boundary: tests use an in-memory fake.
abstract interface class KeyStore {
  Future<List<int>?> read(String name);
  Future<void> write(String name, List<int> value);
}

/// Android Keystore-backed storage / iOS Keychain, readable after the first
/// unlock and never migrated to another device.
class SecureKeyStore implements KeyStore {
  const SecureKeyStore([
    this._storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> read(String name) async {
    final value = await _storage.read(key: name);
    return value == null ? null : base64Decode(value);
  }

  @override
  Future<void> write(String name, List<int> value) =>
      _storage.write(key: name, value: base64Encode(value));
}
