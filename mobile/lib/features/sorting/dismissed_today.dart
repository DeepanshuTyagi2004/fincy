import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/providers.dart';

/// Where the IST day the "left to categorise" line was last put away is kept
/// (`2026-12-24`). Empty or unreadable means never.
const uncategorisedDismissedKey = 'uncategorised_dismissed_day';

String _dayOf(DateTime utc) => istNow(utc).toIso8601String().substring(0, 10);

/// The IST day the line was put away on; null when never. Loading until the
/// key store answers, so the line never flashes before it.
class UncategorisedDismissed extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    try {
      final stored = await ref
          .read(keyStoreProvider)
          .read(uncategorisedDismissedKey);
      return stored == null || stored.isEmpty ? null : utf8.decode(stored);
    } on Object {
      // Unreadable counts as never put away.
      return null;
    }
  }

  /// Puts the line away on every screen until 12 am IST. The live clock, not
  /// [nowProvider], which holds its value for the life of the process. A
  /// failed write is not an error: it then lasts only for this session.
  Future<void> dismiss() async {
    final day = _dayOf(ref.read(clockSourceProvider)());
    state = AsyncData(day);
    try {
      await ref
          .read(keyStoreProvider)
          .write(uncategorisedDismissedKey, utf8.encode(day));
    } on Object {
      // Nothing to tell the user.
    }
  }
}

final uncategorisedDismissedProvider =
    AsyncNotifierProvider<UncategorisedDismissed, String?>(
      UncategorisedDismissed.new,
    );

/// Whether the line is put away now. Ticks each minute only while it is, so
/// the line is back at 12 am even with the app left open.
final uncategorisedHiddenProvider = Provider<bool>((ref) {
  final dismissed = ref.watch(uncategorisedDismissedProvider);
  if (dismissed.isLoading && !dismissed.hasValue) return true;
  final day = dismissed.value;
  if (day == null) return false;
  final now = ref.watch(clockSourceProvider);
  if (day != _dayOf(now())) return false;
  ref.watch(clockProvider);
  return true;
});
