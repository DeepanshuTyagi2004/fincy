import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/ripple.dart';
import 'notice_prefs.dart';

enum InboxKind { payment, budget, split, security, pattern }

/// One notification. A payment is described by its data so the screen words
/// it in the current language; the other kinds carry the [title] and [body]
/// their feature wrote.
class InboxItem {
  const InboxItem({
    required this.id,
    required this.kind,
    required this.at,
    this.read = false,
    this.entry,
    this.title,
    this.body,
    this.pattern,
  });

  final int id;
  final InboxKind kind;

  /// When it happened (UTC).
  final DateTime at;
  final bool read;

  /// Payment only: the ledger entry, so the row looks and opens like the same
  /// payment in every other list.
  final LedgerEntry? entry;

  /// Payment only: money came in (the entry's effective class is income).
  bool get received => entry?.ledgerClass == LedgerClass.income;

  /// Other kinds: the heading and the text.
  final String? title;
  final String? body;

  /// Pattern only: the habit Fincy noticed; the screen words it.
  final PatternCandidate? pattern;

  InboxItem asRead() => InboxItem(
    id: id,
    kind: kind,
    at: at,
    read: true,
    entry: entry,
    title: title,
    body: body,
    pattern: pattern,
  );
}

/// The most notifications kept; the oldest drop first.
const inboxLimit = 100;

/// The notifications inbox, newest first. Payments arrive by themselves from
/// the money ripple; budget alerts, splits and security notices come from
/// their features through [add]. Kept in memory for now; saving it across
/// launches is left for integration.
class InboxNotifier extends Notifier<List<InboxItem>> {
  int _lastId = 0;

  // Patterns already announced, so a candidate emitted again is not.
  final _announced = <String>{};

  @override
  List<InboxItem> build() {
    // A wipe rebuilds this same object; the next ledger's ids are its own.
    _announced.clear();
    ref.listen(moneyRippleProvider, (_, next) {
      final event = next.value;
      if (event == null) return;
      for (final e in event.entries.reversed) {
        // Transfers, card bills and rows to review are not announced.
        if (e.ledgerClass != LedgerClass.spend &&
            e.ledgerClass != LedgerClass.income) {
          continue;
        }
        _insert(InboxKind.payment, e.occurredAt, entry: e);
      }
    });
    ref.listen(patternsProvider, (_, next) {
      // Not a reload's previous value: after a wipe that is the old user's.
      final patterns = next.unwrapPrevious().value;
      for (final c in patterns ?? const <PatternCandidate>[]) {
        if (c.status != PatternStatus.suggested) continue;
        if (!_announced.add(c.id)) continue;
        _insert(InboxKind.pattern, ref.read(nowProvider), pattern: c);
      }
    });
    return const [];
  }

  /// Adds a budget, split or security notice.
  void add({
    required InboxKind kind,
    required DateTime at,
    required String title,
    required String body,
  }) => _insert(kind, at, title: title, body: body);

  void _insert(
    InboxKind kind,
    DateTime at, {
    LedgerEntry? entry,
    String? title,
    String? body,
    PatternCandidate? pattern,
  }) {
    // A type the user turned off in Settings never reaches the inbox.
    if (!ref.read(noticePrefsProvider).contains(kind)) return;
    final item = InboxItem(
      id: ++_lastId,
      kind: kind,
      at: at,
      entry: entry,
      title: title,
      body: body,
      pattern: pattern,
    );
    state = [item, ...state].take(inboxLimit).toList();
  }

  void markRead(int id) {
    state = [for (final i in state) i.id == id ? i.asRead() : i];
  }

  void markAllRead() {
    state = [for (final i in state) i.asRead()];
  }

  void clear() => state = const [];
}

final inboxProvider = NotifierProvider<InboxNotifier, List<InboxItem>>(
  InboxNotifier.new,
);

/// How many notifications are unread, for the bell's badge.
final inboxUnreadProvider = Provider<int>(
  (ref) => ref.watch(inboxProvider).where((i) => !i.read).length,
);
