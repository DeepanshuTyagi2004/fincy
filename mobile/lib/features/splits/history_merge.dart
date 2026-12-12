/// Where an item sits in a history: its day, then when it was saved. Newest
/// first, so a "later" stamp is a newer one.
typedef HistoryStamp = ({DateTime on, DateTime at});

/// Negative when [a] is newer than [b] (the order a history is shown in).
int compareStamps(HistoryStamp a, HistoryStamp b) {
  final c = b.on.compareTo(a.on);
  return c != 0 ? c : b.at.compareTo(a.at);
}

/// Splits and settle-ups come in two paged streams. Until a stream is read
/// to its end, older items of the other one may be missing between what is
/// loaded, so only what is as new as the newest of the streams' oldest loaded
/// stamps is shown. Null when both streams are read to the end: show all.
///
/// A stream with nothing loaded has no stamp and is left out.
HistoryStamp? historyCutoff({
  required HistoryStamp? splitsOldest,
  required bool splitsMore,
  required HistoryStamp? settlesOldest,
  required bool settlesMore,
}) {
  final held = <HistoryStamp>[
    if (splitsMore && splitsOldest != null) splitsOldest,
    if (settlesMore && settlesOldest != null) settlesOldest,
  ];
  if (held.isEmpty) return null;
  return held.reduce((a, b) => compareStamps(a, b) <= 0 ? a : b);
}

/// Which streams to read next: the one whose oldest loaded item is the newest
/// (it is what holds the history back), or both when they are level or one
/// has nothing loaded. Never a stream that has no page left.
({bool splits, bool settles}) historyFetch({
  required HistoryStamp? splitsOldest,
  required bool splitsMore,
  required HistoryStamp? settlesOldest,
  required bool settlesMore,
}) {
  if (!splitsMore || !settlesMore) {
    return (splits: splitsMore, settles: settlesMore);
  }
  if (splitsOldest == null || settlesOldest == null) {
    return (splits: true, settles: true);
  }
  final c = compareStamps(splitsOldest, settlesOldest);
  return (splits: c <= 0, settles: c >= 0);
}
