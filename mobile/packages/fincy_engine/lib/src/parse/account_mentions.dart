/// Every account a message names, each found once, with whose it is. The
/// direction of a transfer, the account a payment is stored under and the
/// own-transfer rule all read this one list.
library;

import 'bundle.dart';

/// Whose account a message says it is: the reader's, someone or something
/// else's (a payee, a loan, a deposit), or not said.
enum AccountRole { own, other, unclear }

final class AccountMention {
  const AccountMention({
    required this.at,
    required this.ending,
    required this.role,
    this.person = false,
    this.moneyFrom = false,
    this.moneyTo = false,
    this.purpose = false,
  });

  /// Where the account is named in the message.
  final int at;

  /// The last four digits, or null when it is named with no number.
  final String? ending;
  final AccountRole role;

  /// A person's name owns it.
  final bool person;

  /// "from a/c" or "from your a/c"; "to a/c" or "to your a/c".
  final bool moneyFrom;
  final bool moneyTo;

  /// A loan, deposit, folio, bill or payee's account.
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
final _fullNumber = RegExp(
  r'(?:\ba/c|\byour\s+(?:[\w-]+\s+){0,2}?(?:acct|account))'
  r'\s*(?:no\.?\s*)?(\d{9,18})(?!\d)',
  caseSensitive: false,
);

/// An account with no number: "your a/c".
final _bareNoun = RegExp(r'\b(?:a/c|acct|account)\b', caseSensitive: false);

/// Where the account itself starts inside a match: what stands before it says
/// whose it is.
final _noun = RegExp(
  r'\b(?:a/c|acct|account|acc|ac|card|bank|sfb)\b|[x*]|\d',
  caseSensitive: false,
);
final _cardNoun = RegExp(r'^card', caseSensitive: false);

/// How much text on each side of an account says whose it is.
const _reach = 60;

// What follows the number.
final _ownAfter = RegExp(
  r'^\s*(?:[(\[]\s*(?:(?:linked to|which is|it is|held by)\s+)?'
  r'(?:your|ur|self|own)\b'
  r'|,\s*(?:your|ur)\s+(?:[\w-]+\s+){0,3}?(?:a/c|acct|account|ac)\b'
  r'|(?:of\s+yours|linked to (?:your|ur))\b)',
  caseSensitive: false,
);
final _nameAfter = RegExp(
  r'^\s*(?:of\s+([a-z]+)|\(\s*([a-z]+)(?:[ .]+[a-z]+){0,2}[ .]*\))',
  caseSensitive: false,
);

// What stands before the account.
final _purposeWord = RegExp(
  r'\b(?:loan|ppf|rd|fd|folio)\s+$',
  caseSensitive: false,
);
final _purposeBefore = RegExp(
  r'(?:\b(?:loan|ppf|rd|fd|folio|bill|beneficiary|payee|sender|remitter)'
  r'|\bfor(?:\s+the)?|\b(?:bill|recharge) (?:for|of)(?:\s+your)?)\s*$',
  caseSensitive: false,
);
final _ownBefore = RegExp(
  r'(?:\b(?:your|ur)\s+(?:[\w-]+\s+){0,3}'
  r'|(?<!\band )(?<!& )\bdebited from\s+|\bby debit to\s+)$',
  caseSensitive: false,
);

/// "sent by MOHAN from a/c".
final _senderBefore = RegExp(
  r'\bby\s+([a-z]+)(?:\s+[a-z]+){0,3}?\s+from\s+$',
  caseSensitive: false,
);
final _wordBefore = RegExp(r"\b([a-z]+)(?:'s)?\s+$", caseSensitive: false);

/// Money sent to an account: "to a/c", never "credited to a/c".
final _sentToBefore = RegExp(
  r'(?<!\bcredited )\bto\s+(?:the\s+)?$',
  caseSensitive: false,
);
final _fromBefore = RegExp(
  r'\bfrom\s+(?:(?:your|ur)\s+(?:[\w-]+\s+){0,3})?$',
  caseSensitive: false,
);
final _toBefore = RegExp(
  r'(?<!\bcredited )\bto\s+(?:(?:your|ur)\s+(?:[\w-]+\s+){0,3})?$',
  caseSensitive: false,
);

final _sentenceEnd = RegExp(r'\.\s|[;\n]');

/// The accounts [text] names, in the order they stand. [bankWords] are the
/// words that name a bank (see [ParserBundle.bankWords]): never a person.
List<AccountMention> accountMentions(
  String text, [
  Set<String> bankWords = const {},
]) {
  final found = <(int, int, String?)>[];
  for (final m in accountPattern.allMatches(text)) {
    found.add((m.start, m.end, m[1] ?? m[2]));
  }
  for (final m in _fullNumber.allMatches(text)) {
    if (!found.any((f) => m.start < f.$2 && f.$1 < m.end)) {
      found.add((m.start, m.end, m[1]));
    }
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  // The nouns no number claimed, in one pass along the sorted matches.
  var i = 0;
  final bare = <(int, int, String?)>[];
  for (final m in _bareNoun.allMatches(text)) {
    while (i < found.length && found[i].$2 <= m.start) {
      i++;
    }
    if (i >= found.length || m.start < found[i].$1) {
      bare.add((m.start, m.end, null));
    }
  }
  final all = [...found, ...bare]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final f in all) _mention(text, f.$1, f.$2, f.$3, bankWords)];
}

AccountMention _mention(
  String text,
  int start,
  int end,
  String? number,
  Set<String> bankWords,
) {
  final match = text.substring(start, end);
  final noun = start + (_noun.firstMatch(match)?.start ?? 0);
  final head = text.substring(noun < _reach ? 0 : noun - _reach, noun);
  var tail = text.substring(
    end,
    end + _reach < text.length ? end + _reach : text.length,
  );
  tail = tail.substring(0, _sentenceEnd.firstMatch(tail)?.start ?? tail.length);

  bool name(String? word) {
    if (word == null) return false;
    final lower = word.toLowerCase();
    return !_plainWords.contains(lower) && !bankWords.contains(lower);
  }

  // A card is never read as a person's by the word before it.
  final card = _cardNoun.hasMatch(text.substring(noun, end));
  final after = _nameAfter.firstMatch(tail);
  final ownAfter = _ownAfter.hasMatch(tail);
  final namedAfter = !ownAfter && name(after?[1] ?? after?[2]);
  final ownBefore = _ownBefore.hasMatch(head);
  final namedBefore =
      !card &&
      !ownBefore &&
      (name(_wordBefore.firstMatch(head)?[1]) ||
          name(_senderBefore.firstMatch(head)?[1]));
  final person = namedAfter || namedBefore;
  final role = ownAfter
      ? AccountRole.own
      : person || _purposeBefore.hasMatch(head)
      ? AccountRole.other
      : ownBefore
      ? AccountRole.own
      : _sentToBefore.hasMatch(head)
      ? AccountRole.other
      : AccountRole.unclear;
  return AccountMention(
    at: noun,
    ending: number == null || number.length <= 4
        ? number
        : number.substring(number.length - 4),
    role: role,
    person: person,
    moneyFrom: _fromBefore.hasMatch(head),
    moneyTo: _toBefore.hasMatch(head.replaceFirst(_purposeWord, '')),
    purpose: _purposeBefore.hasMatch(head),
  );
}

/// Words that may stand before an account and are no person's name: plain
/// words, the verbs and prepositions of a bank message, and kinds of account.
const _plainWords = {
  'a', 'an', 'the', 'your', 'ur', 'my', 'this', 'that', 'our', 'other', //
  'own', 'same', 'self', 'yours', 'dear', 'customer', 'user', 'sir', 'madam', //
  'from', 'frm', 'in', 'into', 'of', 'to', 'for', 'on', 'at', 'by', 'with', //
  'via', 'thru', 'through', 'per', 'vide', 'using', 'towards', 'against', //
  'and', 'or', 'is', 'has', 'been', 'was', 'as', 'no', 'not', //
  'alert', 'update', 'info', 'debit', 'credit', 'debited', 'credited', //
  'dr', 'cr', 'paid', 'sent', 'received', 'deposited', 'withdrawn', //
  'transferred', 'transfer', 'transaction', 'txn', 'amount', 'amt', 'rs', //
  'inr', 'upi', 'imps', 'neft', 'rtgs', 'ach', 'nach', 'ecs', 'linked', //
  'bank', 'banks', 'bk', 'bnk', 'sfb', 'coop', 'op', 'gramin', 'co', //
  'payments', 'digital', 'digibank', 'netbanking', 'mobile', //
  'sb', 'gen', 'savings', 'saving', 'sav', 'current', 'salary', 'pension', //
  'nre', 'nro', 'fcnr', 'od', 'cc', 'joint', 'deposit', 'cash', 'trade', //
  'loan', 'ppf', 'rd', 'fd', 'folio', 'demat', 'wallet', 'card', //
  'prepaid', 'escrow', 'virtual', 'flexi', 'sweep', 'staff', 'basic', //
  'regular', 'zero', 'business', 'corporate', 'merchant', 'pmjdy', //
  'jan', 'dhan', 'kisan', 'student', 'mahila', 'women', 'senior', //
  'citizen', 'yuva', 'prestige', 'privilege', 'treasures', 'burgundy', //
  'imperia', 'preferred', 'classic', 'premium', 'premier', 'max', //
  'wealth', 'signature', 'platinum', 'gold', 'silver', 'select', //
  'optima', 'priority', 'advantage', 'edge', 'infinity', 'elite', //
  'royal', 'plus', 'smart', 'super', 'value', 'insta', 'digi',
};
