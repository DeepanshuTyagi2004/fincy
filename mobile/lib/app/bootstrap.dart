import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqlite3/common.dart';

import '../platform/contract.g.dart' show FincyHostApi;
import 'key_store.dart';

const _dbKeyName = 'ledger_db_key';
const _fingerprintKeyName = 'fingerprint_key';
const _dbFileName = 'fincy.db';
const _keyBytes = 32;

/// Waits between the attempts to read a key: a read that throws is retried
/// after each of these, so there are one more attempts than waits.
const keyReadRetryWaits = [
  Duration(milliseconds: 200),
  Duration(milliseconds: 400),
];

/// Thrown by [bootstrap] when `allowFreshStart` is false and opening would
/// have needed a new key or a new database. Nothing was written. Never carries
/// the cause.
class FreshStartRefused implements Exception {
  const FreshStartRefused();

  @override
  String toString() => 'FreshStartRefused: only the app may start a new ledger';
}

/// The key store kept throwing on read, so the keys are unknown. Not the same
/// as a missing key: nothing was written and the database was not touched, so
/// a later launch can still open the ledger. Never carries the cause: it could
/// include key material.
class KeyStoreUnavailable implements Exception {
  const KeyStoreUnavailable();

  @override
  String toString() => 'KeyStoreUnavailable: the key store did not respond';
}

/// The opened engine, and whether the ledger had to start empty because the
/// existing database could not be opened with the stored key.
class AppStart {
  const AppStart({required this.engine, required this.startedFresh});

  final FincyEngine engine;
  final bool startedFresh;
}

/// Throws [StateError] unless the linked SQLite is SQLite3MultipleCiphers.
/// Plain SQLite would ignore `PRAGMA key` and write the ledger unencrypted.
void checkCipher(CommonDatabase db) {
  if (db.select('PRAGMA cipher').isEmpty) {
    throw StateError('SQLite3MultipleCiphers is not linked; refusing to open');
  }
}

/// Keys the database. Any failure becomes a [StateError] without SQL or key
/// text: the sqlite3 exception's text includes the statement.
void applyKey(CommonDatabase db, List<int> key) {
  try {
    db.execute("PRAGMA key = \"x'${_hex(key)}'\"");
  } on Object {
    throw StateError('PRAGMA key failed');
  }
}

/// Opens the encrypted ledger in [dataDir] and the engine on top of it.
///
/// A key read that throws is retried (see [keyReadRetryWaits]), then fails
/// with [KeyStoreUnavailable]: it never counts as a missing key, so a
/// temporary Keychain or Keystore failure cannot reset the ledger. With
/// [startOver] the stored keys are not read: both are replaced, and an
/// existing database is set aside like one whose key was lost.
///
/// With [allowFreshStart] false (the popup and the background read) this
/// never creates a key and never sets a database aside: a missing or invalid
/// key, or a file the key cannot open, throws [FreshStartRefused] before
/// anything is written. Only the app may start over.
Future<AppStart> bootstrap({
  required KeyStore keys,
  required Directory dataDir,
  required String bundleJson,
  required String merchantsJson,
  required String shopWordsJson,
  required FincyHostApi host,
  bool startOver = false,
  bool allowFreshStart = true,
  @visibleForTesting Future<void> Function(FincyEngine engine)? closeEngine,
  @visibleForTesting
  Future<void> Function(Duration) wait = Future<void>.delayed,
}) async {
  final dbRead = startOver ? null : await _read(keys, _dbKeyName, wait);
  final fingerprintRead = startOver
      ? null
      : await _read(keys, _fingerprintKeyName, wait);
  // Both reads are done before any write: a failure leaves the store as it was.
  final file = File('${dataDir.path}/$_dbFileName');
  if (!allowFreshStart &&
      (dbRead == null || fingerprintRead == null || !file.existsSync())) {
    throw const FreshStartRefused();
  }
  final dbKey = dbRead ?? await _create(keys, _dbKeyName);
  final fingerprintKey =
      fingerprintRead ?? await _create(keys, _fingerprintKeyName);

  Future<FincyEngine> open() => FincyEngine.open(
    executor: NativeDatabase.createInBackground(
      file,
      setup: (db) {
        checkCipher(db);
        applyKey(db, dbKey);
        // After the key. WAL lets the background reader and the app share the
        // file; the timeout makes the loser of a write race wait, not fail.
        db.execute('PRAGMA journal_mode=WAL');
        db.execute('PRAGMA busy_timeout=5000');
      },
    ),
    parserBundleJson: bundleJson,
    merchantsJson: merchantsJson,
    shopWordsJson: shopWordsJson,
    fingerprintKey: fingerprintKey,
  );

  var engine = await open();
  try {
    // The engine opens lazily: read once so a wrong key fails here.
    await engine.monthSummary(1970, 1);
    await _excludeFromBackup(host, file);
    return AppStart(engine: engine, startedFresh: false);
  } catch (e) {
    // SQLITE_NOTADB: the file is not a database under this key. Drift wraps
    // errors from its background isolate.
    final cause = e is DriftRemoteException ? e.remoteCause : e;
    if (cause is! SqliteException || cause.resultCode != 26) rethrow;
    if (!allowFreshStart) {
      try {
        await (closeEngine ?? (e) => e.close())(engine);
      } on Object {
        // Nothing was changed; the engine goes with the process.
      }
      throw const FreshStartRefused();
    }
    try {
      await (closeEngine ?? (e) => e.close())(engine);
    } on Object {
      // The file is unreadable anyway; rename it regardless.
    }
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    _setAsideUnreadable(file, stamp);
    engine = await open();
    await engine.monthSummary(1970, 1);
    await _excludeFromBackup(host, file);
    return AppStart(engine: engine, startedFresh: true);
  }
}

/// SQLite's side files go with the database file they belong to.
const _sideSuffixes = ['', '-journal', '-wal', '-shm'];

/// Keeps the ledger and its side files out of iOS backups (a no-op on
/// Android). Best effort: the file is encrypted with a key that never leaves
/// the device, so a failure must not block the launch. Side files that SQLite
/// has not created yet are skipped; the database file carries the data.
Future<void> _excludeFromBackup(FincyHostApi host, File file) async {
  for (final suffix in _sideSuffixes) {
    final path = '${file.path}$suffix';
    if (!File(path).existsSync()) continue;
    try {
      await host.excludeFromBackup(path);
    } on Object {
      // Never logged: the error text may carry the path.
    }
  }
}

final _setAsideName = RegExp(r'\.unreadable-(\d+)(?:-journal|-wal|-shm)?$');

/// Moves the unreadable database and its side files out of the way, and
/// deletes every older set: without the lost key they can never be opened,
/// so only the newest is kept.
void _setAsideUnreadable(File file, int stamp) {
  for (final suffix in _sideSuffixes) {
    final side = File('${file.path}$suffix');
    if (side.existsSync()) {
      side.renameSync('${file.path}.unreadable-$stamp$suffix');
    }
  }
  final prefix = file.uri.pathSegments.last;
  for (final entity in file.parent.listSync()) {
    final name = entity.uri.pathSegments.last;
    final match = name.startsWith(prefix)
        ? _setAsideName.firstMatch(name)
        : null;
    if (match != null && match.group(1) != '$stamp') entity.deleteSync();
  }
}

/// The stored key, or null when it is missing or not exactly 32 bytes (the
/// caller makes a new one, and an old database that needed the lost key is set
/// aside). A read that throws is retried, then [KeyStoreUnavailable]. Never
/// rethrows the cause: the error text could carry key material.
Future<List<int>?> _read(
  KeyStore keys,
  String name,
  Future<void> Function(Duration) wait,
) async {
  for (var attempt = 0; ; attempt++) {
    try {
      final existing = await keys.read(name);
      return existing != null && existing.length == _keyBytes ? existing : null;
    } on Object {
      if (attempt == keyReadRetryWaits.length) {
        throw const KeyStoreUnavailable();
      }
      await wait(keyReadRetryWaits[attempt]);
    }
  }
}

Future<List<int>> _create(KeyStore keys, String name) async {
  final random = Random.secure();
  final created = List<int>.generate(_keyBytes, (_) => random.nextInt(256));
  await keys.write(name, created);
  return created;
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
