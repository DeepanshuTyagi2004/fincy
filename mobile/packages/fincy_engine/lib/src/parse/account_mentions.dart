/// Every account a message names, each found once, with what the text says of
/// it: which side of the payment it is on, and whether it is clearly the
/// reader's or clearly someone else's. Where the text does not say, nothing is
/// guessed: the callers then read the message as if no rule applied.
library;

/// Which way the text says money moved at an account: "from a/c X" and
/// "a/c X debited" are [out], "to a/c X" and "a/c X credited" are [into].
enum MoneySide { out, into }

final class AccountMention {
  const AccountMention({
    required this.at,
    required this.ending,
    required this.masked,
    required this.card,
    required this.side,
    required this.movedBy,
    required this.yours,
    required this.someones,
    required this.named,
    required this.purpose,
  });

  /// Where the account is named in the message.
  final int at;

  /// The last four digits, or null when it is named with no number.
  final String? ending;

  /// Named by a mask or a short number, not in full.
  final bool masked;

  /// A card, not an account.
  final bool card;

  /// Null when the text does not say.
  final MoneySide? side;

  /// The word before "from" or "to": "transferred" in "transferred to a/c".
  final String? movedBy;

  /// "your a/c", with nothing but a kind of account or the sending bank's own
  /// name between. "Your Airtel account" is an account with Airtel.
  final bool yours;

  /// A name owns it: "from RAVI a/c", "a/c X of RAVI", "RAVI's a/c". Any word
  /// that is neither a kind of account nor the sending bank's name is one. With
  /// no "from" or "of", only a name in capitals is: "RAVI a/c X debited".
  final bool someones;

  /// A word that may be a name stands before it, whatever the text says of it:
  /// "to RAVI a/c X", "to SavingsMax a/c X".
  final bool named;

  /// A loan, a deposit, a bill or a payee's account: what is paid, never what
  /// pays.
  final bool purpose;
}

/// An account or card named by a number that is masked or short.
final accountPattern = RegExp(
  // "Ac" (PNB) only before a mask, so "AC" in a name is not an account. The
  // bare words ("Bank XX1001", "from XXXXXX9722") only before a mask too.
  r'(?:(?:a/c|acct|account|card|\bacc\b|\bac(?=\s*[x*]))'
  r'(?:\s*(?:no\.?|number))?\s*(?:bill\s+)?(?:ending(?:\s*with)?\s*)?'
  r'|\bbank\s+(?=[x*]{2})|\b(?:from|your)\s+(?=[x*]{4})'
  r'|\bequitas-(?=\d{4}\b)|\bsfb cc\s+)'
  // Masked, whatever stands before the mask: "9xxx0001", "011-222***-333".
  r'(?:(?:\d[\d-]{0,11})?(?:[x*]+|\.{3})[-x*]*\s?(\d{3,18})|(\d{3,6}))(?!\d)',
  caseSensitive: false,
);

/// An account written in full after "a/c" or "your account". It does not let
/// an unlisted sender's message through, as a mask does.
final fullNumberPattern = RegExp(
  r'(?:\ba/c|\byour\s+(?:[\w-]+\s+){0,2}?(?:acct|account))'
  r'\s*(?:no\.?\s*)?(\d{9,18})(?!\d)',
  caseSensitive: false,
);

/// An account with no number: "your a/c".
final _bareNoun = RegExp(r'\b(?:a/c|acct|account|ac)\b', caseSensitive: false);

/// Where the account itself starts inside a match: what stands before it says
/// whose it is.
final _noun = RegExp(
  r'\b(?:a/c|acct|account|acc|ac|card|bank|sfb)\b|[x*]|\d',
  caseSensitive: false,
);

/// How much text on each side of an account is read.
const _reach = 60;

/// The accounts [text] names, in the order they stand. [bankWords] are the
/// words that name the sending bank ([BankInfo.words]), [anyBank] those of
/// every bank. "From SBI a/c X" in another bank's message is no sign of the
/// reader's own account, but nor is SBI a person.
List<AccountMention> accountMentions(
  String text, {
  Set<String> bankWords = const {},
  Set<String> anyBank = const {},
}) {
  final found = <(int, int, String?, bool)>[];
  for (final m in accountPattern.allMatches(text)) {
    found.add((m.start, m.end, m[1] ?? m[2], true));
  }
  for (final m in fullNumberPattern.allMatches(text)) {
    if (!found.any((f) => m.start < f.$2 && f.$1 < m.end)) {
      found.add((m.start, m.end, m[1], false));
    }
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  // The nouns no number claimed, in one pass along the sorted matches.
  var i = 0;
  final bare = <(int, int, String?, bool)>[];
  for (final m in _bareNoun.allMatches(text)) {
    while (i < found.length && found[i].$2 <= m.start) {
      i++;
    }
    if (i >= found.length || m.start < found[i].$1) {
      bare.add((m.start, m.end, null, false));
    }
  }
  final all = [...found, ...bare]..sort((a, b) => a.$1.compareTo(b.$1));
  // Capitals mark a name only in a message not written in capitals.
  final capitalsName = _lowerVerb.hasMatch(text);
  return [
    for (final (start, end, number, masked) in all)
      _mention(
        text,
        start,
        end,
        number,
        masked: masked,
        capitalsName: capitalsName,
        bankWords: bankWords,
        anyBank: anyBank,
      ),
  ];
}

final _lowerVerb = RegExp('debited|credited');

AccountMention _mention(
  String text,
  int start,
  int end,
  String? number, {
  required bool masked,
  required bool capitalsName,
  required Set<String> bankWords,
  required Set<String> anyBank,
}) {
  final noun =
      start + (_noun.firstMatch(text.substring(start, end))?.start ?? 0);
  final card = text.startsWith(_card, noun);
  final raw = text
      .substring(noun < _reach ? 0 : noun - _reach, noun)
      .trimRight()
      .split(_spaces);
  // The first may be cut off.
  if (noun > _reach) raw.first = '';
  final chunks = [for (final c in raw) c.toLowerCase()];
  if (card && _cardKind.hasMatch(chunks.last)) chunks.removeLast();
  final before = _phraseEndingAt(chunks, chunks.length);
  final tail = text
      .substring(end, end + _reach < text.length ? end + _reach : text.length)
      .toLowerCase();

  bool names(List<String> words) => !_onlyKinds(words, bankWords);

  final saysYour = before.words.any(_your.contains);
  // The words between "your" and the account say what kind it is.
  final kind = saysYour
      ? before.words.sublist(before.words.lastIndexWhere(_your.contains))
      : before.words;
  final ownAfter = _ownAfter.hasMatch(tail);
  final senderPhrase = before.anchor == 'from' && !saysYour
      ? _phraseEndingAt(chunks, before.anchorAt)
      : null;
  final someones =
      !card &&
      !ownAfter &&
      (!saysYour && before.anchor == 'from' && names(before.words) ||
          before.possessive && names(before.words) ||
          capitalsName &&
              !saysYour &&
              before.anchor == null &&
              !before.words.any(_greetings.contains) &&
              _capitals.hasMatch(
                raw.sublist(before.start, chunks.length).join(),
              ) &&
              !_onlyKinds(before.words, anyBank) ||
          // "sent by RAVI from a/c X".
          senderPhrase != null &&
              senderPhrase.anchor == 'by' &&
              names(senderPhrase.words) ||
          names(_ownerAfter(tail)));
  return AccountMention(
    at: noun,
    ending: number == null || number.length <= 4
        ? number
        : number.substring(number.length - 4),
    masked: masked,
    card: card,
    side:
        (before.joined ? null : _sideBefore(before.anchor, before.movedBy)) ??
        _sideAfter(tail),
    movedBy: before.movedBy,
    yours: ownAfter || saysYour && !names(kind),
    someones: someones,
    named: !card && !saysYour && names(before.words),
    purpose:
        before.words.isNotEmpty && _purposes.contains(before.words.last) ||
        before.anchor == 'for' && _billed.contains(before.movedBy),
  );
}

final _card = RegExp('card', caseSensitive: false);
final _cardKind = RegExp(r'^(?:credit|debit)$');
final _spaces = RegExp(r'\s+');

/// The words that stand right before an account, back to the preposition or
/// verb they hang on. [joined] when an "and" or "of" stands between: a name
/// may hold one ("RAM & SONS"), but the verb before it is another account's.
typedef _Phrase = ({
  List<String> words,
  int start,
  String? anchor,
  int anchorAt,
  String? movedBy,
  bool possessive,
  bool joined,
});

/// Reads back from chunk [end]. A number, a comma or the end of a sentence
/// cuts the words off from what stands before them.
_Phrase _phraseEndingAt(List<String> chunks, int end) {
  final words = <String>[];
  var possessive = false;
  _Phrase result(int at, String? anchor) => (
    words: words,
    start: at + 1,
    anchor: anchor,
    anchorAt: at,
    movedBy: anchor == null || at < 1
        ? null
        : chunks[at - 1].replaceAll(_notLetters, ''),
    possessive: possessive,
    joined: _joined(words),
  );
  var i = end - 1;
  for (; i >= 0 && words.length <= _longestName; i--) {
    var chunk = chunks[i];
    if (_title.hasMatch(chunk)) {
      words.insert(0, chunk);
      continue;
    }
    if (_anchors.contains(chunk) ||
        words.isEmpty && _ledgerSigns.contains(chunk)) {
      return result(i, chunk == 'frm' ? 'from' : chunk);
    }
    if (chunk.endsWith("'s")) {
      possessive |= !_nobody.contains(chunk);
      chunk = chunk.substring(0, chunk.length - 2);
    }
    if (!_nameChunk.hasMatch(chunk)) return result(i, null);
    // "SB-GEN" is two words, "Kotak811" one.
    words.insertAll(0, chunk.replaceAll(_digits, '').split('-'));
  }
  return result(i, null);
}

final _capitals = RegExp(r"^[A-Z.'&]+$");
const _greetings = {'dear', 'hi', 'hello'};
const _joins = {'and', '&', 'of'};

/// The "of" of "Bank of India" is part of a name.
bool _joined(List<String> words) => words.indexed.any((w) {
  final (i, word) = w;
  final inBankName =
      word == 'of' && i > 0 && words[i - 1] == 'bank' && i + 1 < words.length;
  return _joins.contains(word) && !inBankName;
});

/// A name of more words than this is not one.
const _longestName = 5;
final _title = RegExp(r'^(?:[a-z]|mr|mrs|ms|dr|shri|smt)\.$');
final _nameChunk = RegExp(r"^(?:&|[a-z]['a-z-]*\d{0,3})$");
final _digits = RegExp(r'\d+$');
final _notLetters = RegExp('[^a-z]');
const _nobody = {"customer's", "user's", "today's"};
const _your = {'your', 'ur'};
const _ledgerSigns = {'dr', 'dr.', 'cr', 'cr.'};
const _anchors = {
  'from', 'frm', 'to', 'into', 'towards', 'by', 'for', 'in', 'on', 'at', //
  'with', 'via', 'thru', 'through', 'using', 'against', 'per', 'is', 'was', //
  'has', 'debited', 'credited', 'debit', 'credit', 'paid', 'sent', //
  'received', 'transferred', 'withdrawn', 'deposited',
};

/// What is paid, not what pays.
const _purposes = {
  'loan', 'ppf', 'rd', 'fd', 'folio', //
  'beneficiary', 'payee', 'sender', 'remitter',
};
const _billed = {'bill', 'recharge'};

MoneySide? _sideBefore(String? anchor, String? movedBy) {
  final charged =
      movedBy != null &&
      (movedBy.startsWith('debit') || _owed.contains(movedBy));
  return switch (anchor) {
    'from' || 'by' || 'debited' || 'debit' || 'dr' || 'dr.' => MoneySide.out,
    'credited' || 'credit' || 'cr' || 'cr.' => MoneySide.into,
    'to' || 'in' || 'into' when charged => MoneySide.out,
    // "UPI linked to a/c X" moves nothing.
    'to' || 'into' || 'towards' when movedBy != 'linked' => MoneySide.into,
    'in' when _arrived.contains(movedBy) => MoneySide.into,
    _ => null,
  };
}

const _owed = {'charged', 'billed'};
const _arrived = {
  'credited', 'credit', 'cr', 'received', 'deposited', 'added', //
};

MoneySide? _sideAfter(String tail) => switch (_verbAfter.firstMatch(tail)?[1]) {
  null => null,
  final verb when verb.startsWith('d') => MoneySide.out,
  _ => MoneySide.into,
};

final _verbAfter = RegExp(
  r'^[\s-]*(?:(?:is|was|has been|has|successfully)\s+){0,2}'
  // "Loan a/c X debited from a/c Y" is Y's debit.
  r'(debited(?!\s+from\b)|credited(?!\s+to\b)|debit|credit|dr|cr)\b(?!\s+card)',
);

// What follows the number.
final _ownAfter = RegExp(
  r'^\s*(?:[(\[]\s*(?:(?:linked to|which is|it is|held by)\s+)?'
  r'(?:your|ur|self|own)\b'
  r'|,\s*(?:your|ur)\s+(?:[\w-]+\s+){0,3}?(?:a/c|acct|account|ac)\b'
  r'(?!\s*(?:no\.?\s*)?[x*\d])'
  r'|(?:of\s+yours|linked to (?:your|ur))\b)',
);
final _bracketAfter = RegExp(r'^\s*\(\s*([a-z][a-z .]*)\)');
final _ofAfter = RegExp(r"^\s*(?:of|held by)\s+((?:[a-z][a-z.']*\s*){1,4})");
final _wordSplit = RegExp('[^a-z]+');

/// The words after an account that say whose it is: "of RAVI KUMAR", "held
/// by RAVI", "(RAVI)".
List<String> _ownerAfter(String tail) {
  final phrase =
      _bracketAfter.firstMatch(tail)?[1] ?? _ofAfter.firstMatch(tail)?[1];
  if (phrase == null) return const [];
  return phrase
      .split(_wordSplit)
      .where((w) => w.isNotEmpty)
      .takeWhile((w) => !_anchors.contains(w) && !_amountWords.contains(w))
      .toList();
}

const _amountWords = {'rs', 'inr', 'and'};

/// Whether [words] only say what kind of account it is. A word that is also a
/// name or a thing ("royal", "gold", "max") counts only after "your", the
/// bank or another kind of account: "SBI Gold a/c", never "GOLD a/c".
bool _onlyKinds(List<String> words, Set<String> bankWords) {
  var known = false;
  for (final word in words) {
    if (_plainWords.contains(word)) continue;
    if (_kinds.contains(word) ||
        _your.contains(word) ||
        bankWords.contains(word) ||
        known && _tiers.contains(word)) {
      known = true;
    } else {
      return false;
    }
  }
  return true;
}

/// Words that say nothing of an owner.
const _plainWords = {
  'the', 'a', 'an', 'my', 'own', 'self', 'you', 'linked', 'same', 'no', //
  'alert', 'update', 'info', 'txn', //
  'upi', 'imps', 'neft', 'rtgs', 'ach', 'nach', 'ecs', 'transfer',
};

/// Kinds of bank account, and product names that are nobody's name.
const _kinds = {
  'bank', 'sfb', 'sb', 'gen', 'savings', 'saving', 'current', 'salary', //
  'pension', 'nre', 'nro', 'od', 'cc', 'joint', 'pmjdy', //
  'burgundy', 'treasures', 'imperia', 'digibank',
};

/// Tiers of an account that are also names or everyday words.
const _tiers = {
  'gold', 'silver', 'platinum', 'royal', 'max', 'wealth', 'prestige', //
  'privilege', 'priority', 'preferred', 'classic', 'premium', 'premier', //
  'signature', 'select', 'advantage', 'elite', 'plus', 'smart', 'super', //
  'regular', 'basic',
};
