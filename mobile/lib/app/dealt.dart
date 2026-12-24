import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'key_store.dart';
import 'payee_tile.dart';
import 'providers.dart';
import 'theme/pigments.dart';

/// Secure-storage name of the group colours. Only hashes of the keys are kept
/// (SECURITY.md): never a group's id or name.
const dealtKey = 'dealt_silks';

/// The categories whose pigments are dealt, in the order they are stored: only
/// ever add to the end.
const _dealtCategories = [
  'transport',
  'shopping',
  'utilities',
  'rent',
  'entertainment',
  'subscriptions',
  'food',
  'personal_transfer',
  'groceries',
  'investments',
  'cash',
  'travel',
];

/// The colour a group wears.
@immutable
class Dealt {
  const Dealt._(this._colour);

  /// Worked out from [key] alone, so it never changes by itself.
  factory Dealt.derived(String key) =>
      Dealt._(stableHash(key) % _dealtCategories.length);

  final int _colour;

  Pigment get pigment => Pigments.of(_dealtCategories[_colour]);

  @override
  bool operator ==(Object other) => other is Dealt && other._colour == _colour;

  @override
  int get hashCode => _colour;
}

/// The colours of the groups made on this phone, remembered across restarts.
class DealDeck {
  DealDeck._(this._keys, this._cards, this._random);

  static Future<DealDeck> load(KeyStore keys, {Random? random}) async {
    final cards = <int, Dealt>{};
    try {
      final bytes = await keys.read(dealtKey);
      if (bytes != null && bytes.isNotEmpty) {
        for (final row in jsonDecode(utf8.decode(bytes)) as List<Object?>) {
          // The third was a flow; rows not kept were payments. Both are gone.
          final [hash, colour, _, keep] = (row as List).cast<int>();
          if (keep == 1 && colour < _dealtCategories.length) {
            cards[hash] = Dealt._(colour);
          }
        }
      }
    } on Object {
      // Unreadable: deal afresh.
      cards.clear();
    }
    return DealDeck._(keys, cards, random ?? Random());
  }

  final KeyStore _keys;
  final Map<int, Dealt> _cards;
  final Random _random;
  Future<void> _saving = Future.value();

  /// What [key] already has, or null.
  Dealt? peek(String key) => _cards[stableHash(key)];

  /// A random colour that is not [avoid] and, while there are others left, not
  /// one of [used] (the colours of the user's groups). Stored nowhere: what a
  /// group will get, shown before it exists. Store it with [keepAs].
  Dealt draw({Dealt? avoid, Iterable<Dealt> used = const []}) {
    final all = [
      for (var i = 0; i < _dealtCategories.length; i++)
        if (Dealt._(i) != avoid) Dealt._(i),
    ];
    final free = all.toSet().difference(used.toSet()).toList();
    final from = free.isEmpty ? all : free;
    return from[_random.nextInt(from.length)];
  }

  /// Stores [dealt] as what [key] has.
  void keepAs(String key, Dealt dealt) {
    _cards[stableHash(key)] = dealt;
    _save();
  }

  /// Finishes when the last deal is stored.
  Future<void> get saved => _saving;

  void _save() {
    final bytes = utf8.encode(
      jsonEncode([
        for (final MapEntry(key: hash, value: card) in _cards.entries)
          [hash, card._colour, 0, 1],
      ]),
    );
    _saving = _saving.then((_) async {
      try {
        await _keys.write(dealtKey, bytes);
      } on Object {
        // Kept in memory for this run.
      }
    });
  }
}

final dealDeckProvider = FutureProvider<DealDeck>(
  (ref) => DealDeck.load(ref.watch(keyStoreProvider)),
);

/// A group's colour, read by a widget straight from the deck. There is no
/// provider per key on purpose: a screen covered by a page pauses its
/// subscriptions, and when the deck changed meanwhile such a provider would
/// rebuild during a build on resume ("setState() or markNeedsBuild() called
/// during build").
extension DealtRef on WidgetRef {
  /// The colour of a group (`group:<id>`): the one dealt when it was made
  /// here, else derived from the key.
  Dealt groupDealt(String key) =>
      watch(dealDeckProvider).value?.peek(key) ?? Dealt.derived(key);
}
