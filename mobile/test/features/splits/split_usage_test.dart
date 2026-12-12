import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/split_usage.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _order(List<String> ids, SplitUsage u) =>
    orderByUsage(ids, (id) => id, (id) => id, u);

void main() {
  test('most used first, then most recent, then as given', () {
    final usage = SplitUsage(
      lastUsedAt: {
        'a': DateTime.utc(2026, 12, 1),
        'b': DateTime.utc(2026, 12, 5),
        'c': DateTime.utc(2026, 12, 9),
      },
      counts: {'a': 4, 'b': 1, 'c': 1},
    );
    expect(_order(['x', 'b', 'y', 'c', 'a'], usage), ['a', 'c', 'b', 'x', 'y']);
  });

  test('an id with a time but no count counts as used once', () {
    final usage = SplitUsage(
      lastUsedAt: {'a': DateTime.utc(2026, 12, 1)},
      counts: const {'b': 2},
    );
    expect(usage.countOf('a'), 1);
    expect(usage.countOf('z'), 0);
    expect(_order(['a', 'b', 'c'], usage), ['b', 'a', 'c']);
  });

  test('same count: the one with a last-used time comes first', () {
    final usage = SplitUsage(
      lastUsedAt: {'a': DateTime.utc(2026, 12, 1)},
      counts: const {'b': 1},
    );
    expect(_order(['b', 'a'], usage), ['a', 'b']);
    expect(_order(['a', 'b'], usage), ['a', 'b']);
  });

  test('nothing used: by name, ignoring case', () {
    expect(_order(['b', 'C', 'a'], const SplitUsage()), ['a', 'b', 'C']);
  });

  test('same count and last use: by name, then as given', () {
    final day = DateTime.utc(2026, 12, 1);
    final usage = SplitUsage(
      lastUsedAt: {'b': day, 'a': day},
      counts: const {'b': 2, 'a': 2},
    );
    expect(_order(['b', 'a'], usage), ['a', 'b']);
    // Equal names keep the order given.
    final same = orderByUsage<(String, String)>(
      [('2', 'Sam'), ('1', 'sam')],
      (e) => e.$1,
      (e) => e.$2,
      const SplitUsage(),
    );
    expect([for (final e in same) e.$1], ['2', '1']);
  });

  test('a copy without use counts still reads, and counts round-trip', () {
    final old = SplitSnapshot.fromJson({
      'meId': 'm',
      'groups': <Object?>[],
      'people': <Object?>[],
      'groupMembers': <String, Object?>{},
    });
    expect(old.useCount, isEmpty);
    final next = old.withUsage(
      {'a': DateTime.utc(2026, 12, 1)},
      const {'a': 3},
    );
    expect(SplitSnapshot.fromJson(next.toJson()).useCount, {'a': 3});
  });
}
