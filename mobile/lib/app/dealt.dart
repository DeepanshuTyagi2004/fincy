import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/silk.dart';
import 'key_store.dart';
import 'payee_tile.dart';
import 'providers.dart';
import 'theme/pigments.dart';

/// Secure-storage name of the dealt colours. Only hashes of the keys are kept
/// (SECURITY.md): never a payee, an amount or a group's name.
const dealtKey = 'dealt_silks';

/// The categories whose pigments are dealt (`ASK_SILKS`, studio/more.js).
const _dealtCategories = [
  'transport',
  'shopping',
  'utilities',
  'health',
  'entertainment',
  'subscriptions',
  'food',
  'personal_transfer',
];

/// The silk a card or a group wears: a colour and one of the four flows.
class Dealt {
  const Dealt(this._colour, this._flow);

  /// Worked out from [key] alone, so it never changes by itself.
  factory Dealt.derived(String key) {
    final hash = stableHash(key);
    return Dealt(
      hash % _dealtCategories.length,
      hash ~/ _dealtCategories.length % _flows.length,
    );
  }

  static const _flows = [
    SilkFlow.ribbon,
    SilkFlow.drape,
    SilkFlow.veils,
    SilkFlow.strands,
  ];

  final int _colour;
  final int _flow;

  Pigment get pigment => Pigments.of(_dealtCategories[_colour]);
  SilkFlow get flow => _flows[_flow];

  @override
  bool operator ==(Object other) =>
      other is Dealt && other._colour == _colour && other._flow == _flow;

  @override
  int get hashCode => Object.hash(_colour, _flow);
}

typedef _Card = ({Dealt dealt, bool keep});

/// The colours dealt on this phone, remembered across restarts.
class DealDeck {
  DealDeck._(this._keys, this._cards, this._random);

  /// Cards remembered; the oldest not-kept one goes first.
  static const limit = 200;

  static Future<DealDeck> load(KeyStore keys, {Random? random}) async {
    final cards = <int, _Card>{};
    try {
      final bytes = await keys.read(dealtKey);
      if (bytes != null && bytes.isNotEmpty) {
        for (final row in jsonDecode(utf8.decode(bytes)) as List<Object?>) {
          final [hash, colour, flow, keep] = (row as List).cast<int>();
          if (colour < _dealtCategories.length && flow < Dealt._flows.length) {
            cards[hash] = (dealt: Dealt(colour, flow), keep: keep == 1);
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
  final Map<int, _Card> _cards;
  final Random _random;
  Future<void> _saving = Future.value();

  /// What [key] already has, or null.
  Dealt? peek(String key) => _cards[stableHash(key)]?.dealt;

  /// What [key] has; a new one is dealt at random, never with the colour or
  /// the flow dealt last. [keep] (a group) is not pushed out by payments.
  Dealt of(String key, {bool keep = false}) {
    final hash = stableHash(key);
    final held = _cards[hash];
    if (held != null) return held.dealt;
    final last = _cards.isEmpty ? null : _cards.values.last.dealt;
    final dealt = Dealt(
      _other(_dealtCategories.length, last?._colour),
      _other(Dealt._flows.length, last?._flow),
    );
    _cards[hash] = (dealt: dealt, keep: keep);
    if (_cards.length > limit) {
      _cards.remove(
        _cards.keys.firstWhere(
          (k) => !_cards[k]!.keep,
          orElse: () => _cards.keys.first,
        ),
      );
    }
    _save();
    return dealt;
  }

  /// A number below [count] that is not [last].
  int _other(int count, int? last) {
    if (last == null) return _random.nextInt(count);
    final pick = _random.nextInt(count - 1);
    return pick < last ? pick : pick + 1;
  }

  /// A random silk that is not [avoid], stored nowhere: what a group will get,
  /// shown before it exists. Store it with [keepAs].
  Dealt draw({Dealt? avoid}) => Dealt(
    _other(_dealtCategories.length, avoid?._colour),
    _other(Dealt._flows.length, avoid?._flow),
  );

  /// Stores [dealt] as what [key] has, kept like a group's colour.
  void keepAs(String key, Dealt dealt) {
    _cards[stableHash(key)] = (dealt: dealt, keep: true);
    _save();
  }

  /// Finishes when the last deal is stored.
  Future<void> get saved => _saving;

  void _save() {
    final bytes = utf8.encode(
      jsonEncode([
        for (final MapEntry(key: hash, value: card) in _cards.entries)
          [hash, card.dealt._colour, card.dealt._flow, card.keep ? 1 : 0],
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

/// The dealt silk, read by a widget straight from the deck. Use these, not
/// [dealtProvider] / [groupDealtProvider]: a screen covered by a page pauses
/// its subscriptions, and when the deck changed meanwhile a provider derived
/// from it rebuilds during a build on resume ("setState() or markNeedsBuild()
/// called during build"). Watching [dealDeckProvider] itself has no provider
/// in between.
extension DealtRef on WidgetRef {
  /// [dealtProvider] for [key].
  Dealt dealt(String key) =>
      watch(dealDeckProvider).value?.of(key) ?? Dealt.derived(key);

  /// [groupDealtProvider] for [key].
  Dealt groupDealt(String key) =>
      watch(dealDeckProvider).value?.peek(key) ?? Dealt.derived(key);
}

/// The silk of the asking card for [key] (`payment:12`): dealt on first sight
/// and kept. Until the deck is read it is derived from the key.
final dealtProvider = Provider.family<Dealt, String>(
  (ref, key) =>
      ref.watch(dealDeckProvider).value?.of(key) ?? Dealt.derived(key),
);

/// The silk of a group (`group:<id>`): the one dealt when it was made
/// (`DealDeck.of(key, keep: true)`), else derived from the key.
final groupDealtProvider = Provider.family<Dealt, String>(
  (ref, key) =>
      ref.watch(dealDeckProvider).value?.peek(key) ?? Dealt.derived(key),
);
