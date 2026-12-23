import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the database key and the fingerprint key live. The platform
/// boundary: tests use an in-memory fake.
abstract interface class KeyStore {
  Future<List<int>?> read(String name);
  Future<void> write(String name, List<int> value);
}

/// Android Keystore-backed storage / iOS Keychain, readable after the first
/// unlock and never migrated to another device. `resetOnError` is off: its
/// default wipes every entry on one decrypt error. A failed read throws
/// instead; for the database keys, the session and the device id that is not
/// a missing entry.
class SecureKeyStore implements KeyStore {
  const SecureKeyStore([
    this._storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> read(String name) async {
    return decodeStoredKey(await _storage.read(key: name));
  }

  @override
  Future<void> write(String name, List<int> value) =>
      _storage.write(key: name, value: base64Encode(value));
}

/// Decodes a stored key; null when absent or not valid base64, so the caller
/// generates a fresh one.
List<int>? decodeStoredKey(String? value) {
  if (value == null) return null;
  try {
    return base64Decode(value);
  } on FormatException {
    return null;
  }
}
