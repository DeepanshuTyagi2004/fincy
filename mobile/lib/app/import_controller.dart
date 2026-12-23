import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/android_bridge.dart';
import '../platform/contract.g.dart';
import 'auth/auth_state.dart';
import 'ledger_writes.dart';
import 'providers.dart';

/// Where the SMS history import stands.
sealed class ImportStatus {
  const ImportStatus();
}

/// Nothing has run yet this session.
final class ImportIdle extends ImportStatus {
  const ImportIdle();
}

/// A run is reading the inbox. Counts are cumulative for the run.
final class ImportRunning extends ImportStatus {
  const ImportRunning(this.progress);

  final ImportProgress progress;
}

/// A parser update is re-reading the inbox once. Counts are the earlier
/// totals plus this pass.
final class ImportRescanning extends ImportStatus {
  const ImportRescanning(this.progress);

  final ImportProgress progress;
}

/// The last run reached the end of the inbox.
final class ImportDone extends ImportStatus {
  const ImportDone(this.progress);

  final ImportProgress progress;
}

/// The last run stopped on an error. Everything saved so far is kept; the
/// next start resumes. [message] is a diagnostic code, never message text.
final class ImportFailed extends ImportStatus {
  const ImportFailed(this.message);

  final String message;
}

/// READ_SMS is not granted (never asked, declined or revoked).
final class ImportPermissionMissing extends ImportStatus {
  const ImportPermissionMissing();
}

/// This platform has no SMS inbox to read (iPhone).
final class ImportUnsupported extends ImportStatus {
  const ImportUnsupported();
}

/// The platform, injected so tests can cover both Android and iPhone.
final platformProvider = Provider<TargetPlatform>(
  (ref) => defaultTargetPlatform,
);

/// The generated host API. Overridden in tests with a fake.
final hostApiProvider = Provider<FincyHostApi>((ref) => FincyHostApi());

final androidBridgeProvider = Provider<AndroidBridge>(
  (ref) => AndroidBridge(
    ref.watch(hostApiProvider),
    ref.watch(engineProvider).gatePolicy,
  ),
);

/// Whether Android has granted READ_SMS; null until the first check ends.
final smsPermissionGrantedProvider = Provider<bool?>(
  (ref) => switch (ref.watch(importControllerProvider)) {
    ImportIdle() => null,
    ImportPermissionMissing() => false,
    _ => true,
  },
);

/// How long to wait before each new read when the first backfill read finds
/// an empty inbox. Android answers an empty cursor for a moment after READ_SMS
/// is granted, before the grant reaches the SMS provider. Tests pass zeros.
final emptyReadRetriesProvider = Provider<List<Duration>>(
  (ref) => const [
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
  ],
);

/// Runs the history import on the engine and reports its status. App-scoped,
/// so a run keeps going when the import page is left.
final importControllerProvider =
    NotifierProvider<ImportController, ImportStatus>(ImportController.new);

class ImportController extends Notifier<ImportStatus> {
  static const _noProgress = ImportProgress(
    scanned: 0,
    admitted: 0,
    parsed: 0,
    duplicates: 0,
    rejected: 0,
    unknown: 0,
    nonFinancial: 0,
    done: false,
  );

  bool _running = false;

  /// The full re-read in flight (or waiting for the run before it).
  Future<void>? _reread;

  /// The run in flight, so [stop] can wait for it.
  Future<void>? _run;

  /// The [requestRun] loop in flight, and whether a request came in during
  /// it (it then runs once more when the current run ends).
  Future<void>? _requests;
  bool _again = false;

  /// Bumped by [stop]: a run that started earlier ends without touching the
  /// ledger or the status again.
  int _epoch = 0;

  /// What earlier runs this session showed. A later run (a catch-up on
  /// resume) adds its counts to these instead of replacing them, so the
  /// import screen never drops back to zero.
  ImportProgress _base = _noProgress;

  /// The run follows a finished one: it stays [ImportDone] and only updates
  /// the counts, so the screen does not flash back to "importing".
  bool _quiet = false;

  @override
  ImportStatus build() {
    final android = ref.read(platformProvider) == TargetPlatform.android;
    // Signing out ends any run and forgets the last result: the next person
    // on this phone starts from nothing.
    ref.listen(authStateProvider, (_, next) {
      if (next is! SignedOut) return;
      _epoch++;
      if (android && ref.mounted) state = const ImportIdle();
    });
    return android ? const ImportIdle() : const ImportUnsupported();
  }

  /// Whether an import may run now: only for a signed-in user whose app is
  /// open (Ready), locked, or finishing first-run setup. Never while signed
  /// out, and so never after the account was deleted. A locked app still reads
  /// for the background alerts (the read needs no key the lock withholds);
  /// every foreground caller is gated by the unlocked screens or by
  /// `CatchUp`, which reads for Ready and Onboarding only.
  bool get _allowed {
    final auth = ref.read(authStateProvider);
    return auth is Ready || auth is Locked || auth is Onboarding;
  }

  /// Ends the run in flight and waits until it has stopped writing, so a
  /// wipe that follows is not undone by a late insert.
  Future<void> stop() async {
    _epoch++;
    try {
      await _run;
    } on Object {
      // The run reports its own failure.
    }
  }

  /// The permission as Android reports it now.
  Future<SmsPermissionStateMsg> permission() =>
      ref.read(androidBridgeProvider).permissionState();

  /// Shows the system prompt. Call only from the disclosure screen's
  /// "Allow SMS access" button. Anything but granted marks the status
  /// permission-missing.
  Future<SmsPermissionStateMsg> requestPermission() async {
    final result = await ref.read(androidBridgeProvider).requestPermission();
    if (result != SmsPermissionStateMsg.granted && ref.mounted) {
      state = const ImportPermissionMissing();
    }
    return result;
  }

  Future<void> openSettings() => ref.read(androidBridgeProvider).openSettings();

  /// Checks the permission, then imports: the backfill if it has not finished,
  /// else a catch-up on newer messages. Does nothing while a run is going or
  /// when nobody is signed in and ready. Safe to call on every open and
  /// resume. It does not end the first-run flow: the onboarding steps do.
  Future<void> start() async {
    if (_running || state is ImportUnsupported || !_allowed) return;
    _running = true;
    final epoch = _epoch;
    final run = _import(epoch);
    _run = run;
    try {
      await run;
    } finally {
      _running = false;
      _run = null;
    }
  }

  /// A run that cannot miss a message that arrived while it ran (#134): when
  /// idle it starts a run; during one it returns the same future and marks one
  /// more run for when the current one ends, however many requests come in.
  /// Completes after the last of them. Waits out a full re-read first.
  Future<void> requestRun() {
    if (_requests != null) {
      _again = true;
      return _requests!;
    }
    return _requests = _runRequested(
      _epoch,
    ).whenComplete(() => _requests = null);
  }

  /// Stops for good once [stop] has run since the request came in (a wipe or
  /// sign-out), so a queued rerun never starts after it.
  Future<void> _runRequested(int epoch) async {
    bool live() => ref.mounted && epoch == _epoch;
    do {
      _again = false;
      while (_running) {
        try {
          await _run;
        } on Object {
          // That run reports its own failure.
        }
      }
      if (!live()) return;
      await start();
    } while (_again && live());
  }

  /// Hard refresh: reads the whole SMS inbox again with the current parser,
  /// even when no parser update asks for it. Adds what the earlier reads
  /// missed and deletes nothing; decisions stay. One read at a time: it waits
  /// for an import that is going, and a second call joins the first. Android
  /// only; the permission and sign-in checks are those of [start].
  Future<void> rereadAll() {
    if (state is ImportUnsupported || !_allowed) return Future.value();
    return _reread ??= _rereadOnce().whenComplete(() => _reread = null);
  }

  Future<void> _rereadOnce() async {
    while (_running) {
      try {
        await _run;
      } on Object {
        // That run reports its own failure.
      }
    }
    if (!_allowed) return;
    _running = true;
    final run = _import(_epoch, rescanAll: true);
    _run = run;
    try {
      await run;
    } finally {
      _running = false;
      _run = null;
    }
  }

  Future<void> _import(int epoch, {bool rescanAll = false}) async {
    try {
      final bridge = ref.read(androidBridgeProvider);
      final engine = ref.read(engineProvider);
      if (!await _granted(bridge)) {
        if (epoch == _epoch) _set(const ImportPermissionMissing());
        return;
      }
      if (!ref.mounted || epoch != _epoch) return;
      final backfillDone = (await engine.importState()).backfillDone;
      if (!ref.mounted || epoch != _epoch) return;
      final previous = state;
      // A catch-up after process start (#125) reads little: it is quiet, and
      // only the engine's own settled signal shows the glow once rows come in.
      _quiet =
          previous is ImportDone ||
          (previous is ImportIdle && backfillDone && !rescanAll);
      _base = previous is ImportDone ? previous.progress : _noProgress;
      if (previous is ImportIdle && _quiet) _set(ImportDone(_noProgress));
      if (!_quiet) _set(ImportRunning(_base));
      // The native side may have been recreated since the last run.
      bridge.newRun(
        mayWrite: await ledgerWriteGuard(ref.read(keyStoreProvider)),
      );
      if (backfillDone) {
        await follow(engine.catchUp(bridge));
      } else {
        await _backfill(engine, bridge, epoch);
      }
      if (!ref.mounted || epoch != _epoch || state is! ImportDone) return;
      // A finished backfill has read the whole inbox already, so a forced
      // re-read follows only a catch-up.
      if ((rescanAll && backfillDone) || await engine.needsRescan()) {
        await _rescan(engine, bridge, epoch);
      }
    } on LedgerWiped {
      if (epoch == _epoch) _set(const ImportIdle());
    } on SmsPermissionRevoked {
      if (epoch == _epoch) _set(const ImportPermissionMissing());
    } on Object catch (e, st) {
      // Debug builds only: the code and stack, never message text.
      if (kDebugMode) debugPrint('import failed: ${_diagnostic(e)}\n$st');
      if (epoch == _epoch) _set(ImportFailed(_diagnostic(e)));
    }
  }

  /// Re-reads only the SMS permission: what a resume inside the catch-up
  /// debounce does (#115). A revoke shows at once; a grant made in Android's
  /// settings starts the import there and then. Before any run this session
  /// it starts the backfill if that has not finished, else marks the import
  /// done without reading, so Home does not wait on it.
  Future<void> recheckPermission() async {
    if (_running || state is ImportUnsupported || !_allowed) return;
    final granted = await _granted(ref.read(androidBridgeProvider));
    if (!ref.mounted || _running) return;
    if (!granted) return _set(const ImportPermissionMissing());
    if (state is ImportPermissionMissing) return start();
    if (state is! ImportIdle) return;
    if (!(await ref.read(engineProvider).importState()).backfillDone) {
      return start();
    }
    if (state is ImportIdle) _set(const ImportDone(_noProgress));
  }

  /// Runs the backfill. A run that reads nothing is read again after each
  /// wait in [emptyReadRetriesProvider] and only then reported done, so an
  /// import started the moment READ_SMS is granted does not end at zero.
  Future<void> _backfill(
    FincyEngine engine,
    AndroidBridge bridge,
    int epoch,
  ) async {
    final waits = ref.read(emptyReadRetriesProvider);
    for (var i = 0; ; i++) {
      final last = i == waits.length;
      final read = await follow(engine.backfill(bridge), finish: last);
      if (read == null || last) return;
      if (read.scanned > 0) {
        _set(ImportDone(_plus(_base, read)));
        return;
      }
      await Future<void>.delayed(waits[i]);
      if (!ref.mounted || epoch != _epoch) return;
    }
  }

  /// Re-reads the inbox once after a parser update, on top of the finished
  /// import's totals, and ends done again. The same messages are read again,
  /// so only what the new parser made of them is added.
  Future<void> _rescan(
    FincyEngine engine,
    AndroidBridge bridge,
    int epoch,
  ) async {
    final base = (state as ImportDone).progress;
    var last = _noProgress;
    await for (final p in engine.rescan(bridge)) {
      if (!ref.mounted || epoch != _epoch) return;
      last = p;
      _set(ImportRescanning(_plusRescan(base, p)));
    }
    if (epoch == _epoch) _set(ImportDone(_plusRescan(base, last)));
  }

  /// A permission that cannot be read counts as not granted: Home then offers
  /// the disclosure instead of claiming messages are on their way.
  Future<bool> _granted(AndroidBridge bridge) async {
    try {
      return await bridge.permissionState() == SmsPermissionStateMsg.granted;
    } on Object {
      return false;
    }
  }

  /// Mirrors [progress], added to the earlier runs' counts, into the
  /// status. A stream that ends without its `done` event still ends the run
  /// as done, never stuck on running. With [finish] false the run is only
  /// shown as running (a retry may follow). Stops (cancelling the stream)
  /// once the controller is disposed, and then returns null; otherwise it
  /// returns this run's own last progress.
  @visibleForTesting
  Future<ImportProgress?> follow(
    Stream<ImportProgress> progress, {
    bool finish = true,
  }) async {
    var last = _noProgress;
    final epoch = _epoch;
    await for (final p in progress) {
      if (!ref.mounted || epoch != _epoch) return null;
      last = p;
      final total = _plus(_base, p);
      _set(
        _quiet || (p.done && finish) ? ImportDone(total) : ImportRunning(total),
      );
    }
    if (epoch != _epoch) return null;
    if (finish && (state is ImportRunning || state is ImportIdle)) {
      _set(ImportDone(_plus(_base, last)));
    }
    return last;
  }

  static ImportProgress _plus(ImportProgress a, ImportProgress b) =>
      ImportProgress(
        scanned: a.scanned + b.scanned,
        admitted: a.admitted + b.admitted,
        parsed: a.parsed + b.parsed,
        duplicates: a.duplicates + b.duplicates,
        rejected: a.rejected + b.rejected,
        unknown: a.unknown + b.unknown,
        nonFinancial: a.nonFinancial + b.nonFinancial,
        done: b.done,
      );

  /// [base] plus what a rescan [pass] found. The rescan reads messages
  /// [base] already counted as scanned, admitted, duplicate or non-financial,
  /// so only parsed, rejected and unknown grow.
  static ImportProgress _plusRescan(ImportProgress base, ImportProgress pass) =>
      ImportProgress(
        scanned: base.scanned,
        admitted: base.admitted,
        parsed: base.parsed + pass.parsed,
        duplicates: base.duplicates,
        rejected: base.rejected + pass.rejected,
        unknown: base.unknown + pass.unknown,
        nonFinancial: base.nonFinancial,
        done: pass.done,
      );

  /// A code or a type name, never `e.toString()`: a database error's text can
  /// carry SQL or data.
  static String _diagnostic(Object e) => switch (e) {
    SmsReadFailure(:final code) || PlatformException(:final code) => code,
    _ => e.runtimeType.toString(),
  };

  void _set(ImportStatus status) {
    if (ref.mounted) state = status;
  }
}
