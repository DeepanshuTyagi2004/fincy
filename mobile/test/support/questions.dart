import 'package:fincy_engine/fincy_engine.dart';

import 'entries.dart';

/// A [CategoryQuestion] built by hand. [guess] null means no guess.
CategoryQuestion question({
  String key = 'swiggy',
  String? rulePattern = 'swiggy',
  String? guess = 'food',
  GuessReason reason = GuessReason.shopWord,
  String? word = 'cafe',
  List<String>? likely,
  int count = 1,
  int totalPaise = 48600,
  String? counterparty = 'Swiggy',
  int id = 1,
}) => CategoryQuestion(
  key: key,
  rulePattern: rulePattern,
  txnIds: [id],
  shown: entry(id: id, counterparty: counterparty),
  count: count,
  totalPaise: totalPaise,
  guess: guess,
  guessReason: guess == null ? GuessReason.none : reason,
  guessWord: word,
  likely: likely ?? [?guess, 'groceries', 'shopping', 'transport'],
  snoozed: false,
);
