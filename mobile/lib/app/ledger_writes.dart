import 'dart:convert';

import 'key_store.dart';

/// Secure-storage name of the mark of the last wipe, shared by every engine.
const _markKey = 'wipe_mark';
const _wiping = 'wiping';

/// A wipe is starting: from now on no read, in any engine, writes to the
/// ledger until [allowLedgerWrites]. Best effort, like the rest of a wipe.
Future<void> blockLedgerWrites(KeyStore keys) async {
  try {
    await _write(keys, _wiping);
  } on Object {
    // The wipe must run anyway.
  }
}

/// Reads may write again: a sign-in, or a wipe that did not happen.
Future<void> allowLedgerWrites(KeyStore keys) => _write(keys, 'open');

/// The app was killed during a wipe: nothing is wiping any more.
Future<void> endInterruptedWipe(KeyStore keys) async {
  try {
    if ((await _mark(keys)).startsWith(_wiping)) await allowLedgerWrites(keys);
  } on Object {
    // Reads stay off until the next sign-in or start.
  }
}

/// Take it when a read starts, then ask it right before each write: false once
/// a wipe has started (or run) since, and when the mark cannot be read. The
/// wipe waits only a few seconds for the ingest lease, so a longer read in
/// another engine is still going while, or after, the ledger is erased.
Future<Future<bool> Function()> ledgerWriteGuard(KeyStore keys) async {
  Future<String?> mark() async {
    try {
      return await _mark(keys);
    } on Object {
      return null;
    }
  }

  final start = await mark();
  return () async {
    final now = await mark();
    return now != null && now == start && !now.startsWith(_wiping);
  };
}

Future<String> _mark(KeyStore keys) async =>
    utf8.decode(await keys.read(_markKey) ?? const [], allowMalformed: true);

/// The time makes every mark new: a read that began before a wipe and a
/// sign-in after it must not see the value it started with.
Future<void> _write(KeyStore keys, String state) => keys.write(
  _markKey,
  utf8.encode('$state ${DateTime.now().microsecondsSinceEpoch}'),
);
