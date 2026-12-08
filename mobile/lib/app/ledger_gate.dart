import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';

/// The settled snapshot (#115). While messages are read, every on-device
/// total would count some rows at their raw class (#95), so the gate holds the
/// last ledger read while settled and lets nothing newer through. When the
/// read settles it reads the ledger again, so the screens switch to the new
/// numbers in one step.
///
/// With no snapshot to hold (the first import, or an empty ledger) the live
/// ledger passes through and [firstRead] is true: the screens then show
/// "Reading your messages" in place of totals, as before #115.
class LedgerGate {
  LedgerGate(this._watchLedger);

  final Stream<List<LedgerEntry>> Function() _watchLedger;

  StreamController<List<LedgerEntry>>? _out;
  StreamSubscription<List<LedgerEntry>>? _live;
  bool _settled = false;

  /// The live read was opened while settled and has not answered yet. Its
  /// first value is still the settled ledger when a read starts before it
  /// lands: the query was queued before the read's first write.
  bool _fresh = false;

  /// The last ledger read while settled.
  List<LedgerEntry>? _snapshot;

  /// A read is going and there is no settled ledger to show meanwhile.
  bool get firstRead => !_settled && (_snapshot?.isEmpty ?? true);

  bool get _holding => !_settled && !_fresh && (_snapshot?.isNotEmpty ?? false);

  /// The ledger for one watcher (one build of `ledgerProvider`); a new call
  /// ends the previous one.
  Stream<List<LedgerEntry>> watch() {
    unawaited(_out?.close());
    final out = _out = StreamController<List<LedgerEntry>>();
    if (_holding) {
      out.add(_snapshot!);
    } else {
      _open();
    }
    return out.stream;
  }

  /// Whether the ledger is settled now (`FincyEngine.watchSettled`).
  void settle(bool settled) {
    final was = _settled;
    _settled = settled;
    if (_out == null) return;
    if (settled && !was) {
      // Read again now: a value read before this moment may be half-read.
      _open();
    } else if (_holding) {
      _closeLive();
    }
  }

  void _open() {
    _closeLive();
    _fresh = _settled;
    _live = _watchLedger().listen(
      _onLedger,
      onError: (Object e, StackTrace st) => _out?.addError(e, st),
    );
  }

  void _onLedger(List<LedgerEntry> entries) {
    if (_settled || _fresh) _snapshot = entries;
    _fresh = false;
    _out?.add(entries);
    if (_holding) _closeLive();
  }

  void _closeLive() {
    unawaited(_live?.cancel());
    _live = null;
  }

  void close() {
    _closeLive();
    unawaited(_out?.close());
  }
}
