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
Future<AppStart> bootstrap({
  required KeyStore keys,
  required Directory dataDir,
  required String bundleJson,
  required FincyHostApi host,
  @visibleForTesting Future<void> Function(FincyEngine engine)? closeEngine,
}) async {
  final dbKey = await _loadOrCreate(keys, _dbKeyName);
  final fingerprintKey = await _loadOrCreate(keys, _fingerprintKeyName);
  final file = File('${dataDir.path}/$_dbFileName');

  Future<FincyEngine> open() => FincyEngine.open(
    executor: NativeDatabase.createInBackground(
      file,
      setup: (db) {
        checkCipher(db);
        applyKey(db, dbKey);
      },
    ),
    parserBundleJson: bundleJson,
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

/// A key that cannot be read or decrypted counts as missing: the caller makes
/// a new one, and an old database that needed the lost key is set aside.
/// Never rethrown: the error text could carry key material.
Future<List<int>> _loadOrCreate(KeyStore keys, String name) async {
  List<int>? existing;
  try {
    existing = await keys.read(name);
  } on Object {
    existing = null;
  }
  if (existing != null && existing.length == _keyBytes) return existing;
  final random = Random.secure();
  final created = List<int>.generate(_keyBytes, (_) => random.nextInt(256));
  await keys.write(name, created);
  return created;
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
