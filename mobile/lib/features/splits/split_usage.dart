/// How often and how lately the user split with each group or person (by id).
/// Drives the order of the Who step: used most first.
class SplitUsage {
  const SplitUsage({this.lastUsedAt = const {}, this.counts = const {}});

  /// When each id was last used.
  final Map<String, DateTime> lastUsedAt;

  /// How many splits each id was in. An id with a last-used time but no count
  /// (a copy saved before counts existed) counts as used once.
  final Map<String, int> counts;

  int countOf(String id) => counts[id] ?? (lastUsedAt.containsKey(id) ? 1 : 0);
}

/// [items] used most first: by use count, then most recent, then by
/// [nameOf] (ignoring case), then as given. Items never used come after the
/// used ones, by name.
List<T> orderByUsage<T>(
  Iterable<T> items,
  String Function(T) idOf,
  String Function(T) nameOf,
  SplitUsage usage,
) {
  final indexed = items.toList().asMap().entries.toList()
    ..sort((a, b) {
      final x = idOf(a.value);
      final y = idOf(b.value);
      final byCount = usage.countOf(y).compareTo(usage.countOf(x));
      if (byCount != 0) return byCount;
      final tx = usage.lastUsedAt[x];
      final ty = usage.lastUsedAt[y];
      if (tx != null && ty != null) {
        final byTime = ty.compareTo(tx);
        if (byTime != 0) return byTime;
      } else if (tx != null || ty != null) {
        return tx == null ? 1 : -1;
      }
      final byName = nameOf(
        a.value,
      ).toLowerCase().compareTo(nameOf(b.value).toLowerCase());
      return byName != 0 ? byName : a.key - b.key;
    });
  return [for (final e in indexed) e.value];
}
