import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// The router path of each tab branch, by branch index. The branch order is
/// fixed; only the order the tabs are shown in changes.
const tabBranchPaths = ['/home', '/insights', '/budgets', '/splits'];

const defaultTabOrder = [0, 1, 2, 3];

const _tabOrderKey = 'tab_order';

/// Whether [order] is a permutation of the four tab branches.
bool _valid(List<int> order) =>
    order.length == tabBranchPaths.length &&
    order.toSet().length == order.length &&
    order.every((i) => i >= 0 && i < tabBranchPaths.length);

List<int>? _parse(String text) {
  final order = <int>[];
  for (final p in text.split(',')) {
    final n = int.tryParse(p.trim());
    if (n == null) return null;
    order.add(n);
  }
  return _valid(order) ? order : null;
}

/// The order the bottom tabs are shown in (decision #181): a list of branch
/// indexes, left to right. Kept in the key store as `"0,1,2,3"`.
class TabOrderNotifier extends Notifier<List<int>> {
  /// Completes once the stored order has been read, so the app can pick its
  /// first tab before the router starts.
  late Future<void> loaded;

  @override
  List<int> build() {
    loaded = _load();
    return defaultTabOrder;
  }

  Future<void> _load() async {
    List<int>? stored;
    try {
      stored = await ref.read(keyStoreProvider).read(_tabOrderKey);
    } on Object {
      return;
    }
    if (stored == null) return;
    final saved = _parse(utf8.decode(stored, allowMalformed: true));
    if (saved != null && ref.mounted) state = saved;
  }

  Future<void> set(List<int> order) async {
    if (!_valid(order)) return;
    final next = List<int>.unmodifiable(order);
    final before = state;
    // Shown at once, so a second move while this one saves starts from it.
    state = next;
    try {
      await ref
          .read(keyStoreProvider)
          .write(_tabOrderKey, utf8.encode(next.join(',')));
    } on Object {
      if (identical(state, next)) state = before;
      rethrow;
    }
  }

  Future<void> reset() => set(defaultTabOrder);
}

final tabOrderProvider = NotifierProvider<TabOrderNotifier, List<int>>(
  TabOrderNotifier.new,
);

/// The path of the first tab in the saved order, read before the router
/// starts so a cold start opens on it without a flash of another tab.
Future<String> firstTabPath(ProviderContainer container) async {
  await container.read(tabOrderProvider.notifier).loaded;
  return tabBranchPaths[container.read(tabOrderProvider).first];
}
