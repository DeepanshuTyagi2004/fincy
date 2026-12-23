import '../domain/money.dart';
import '../domain/transaction.dart';

/// What a `strict` source must say before a generic reading of it counts by
/// itself: many of the newly listed apps and bank domains send offers and
/// requests beside their alerts, so only a plain alert is trusted. Anything
/// else is held for the user, never dropped.

const _amount = r'(?:₹|rs\.?|inr)\s*(?<amount>\d[\d,]*(?:\.\d{1,2})?)';
const _money = r'(?:₹|rs\.?|inr)\s*-?\d[\d,]*(?:\.\d{1,2})?';

/// A name: a few words with no sentence break and none of the words that
/// would carry the sentence on ("last month", "worth", "in 5 minutes").
const _word =
    r'(?!(?:in|on|at|to|from|for|of|is|was|will|your|you|if|when|after|worth'
    r'|last|next|today|now|and|via|using|thru|through|ref|upi|rs|inr)(?![\w@.]))'
    r'(?:(?:(?:dr|mr|mrs|ms|[a-z])\.)+'
    r'|[a-z0-9&()*][a-z0-9&()*_@/.\x27-]*[a-z0-9)*]|[a-z0-9&])';
const _name = '$_word(?:\\s+$_word){0,5}';

const _date =
    r'(?:\d{4}-\d{2}-\d{2}'
    r'|\d{1,2}[-/ ](?:\d{1,2}|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov'
    r'|dec)[a-z]*)(?:[-/ ,\x27]+\d{2,4})?)';
const _time = r'\d{1,2}:\d{2}(?::\d{2})?(?:\s*(?:[ap]m|hrs|ist))?';

/// A plain alert is one short statement. Both limits keep the shapes quick:
/// "12-12-12" splits into dates and separators in ever more ways.
const _longestAlert = 250;
const _mostTails = 5;

/// What may follow the statement: a reference, a date or time, an available
/// balance, the rail, or the bank's own name ([names]).
String _tails(Iterable<String> names) {
  final known = [for (final n in names) RegExp.escape(n)].join('|');
  return '(?:[\\s.,;|()-]*(?:'
      r'(?:upi\s*)?(?:ref(?:erence)?|txn|transaction|utr|rrn)\.?'
      r'(?:\s*(?:no|number|id))?\.?\s*(?:is\s*)?[:#-]?\s*(?=[a-z]*\d)[a-z0-9]{6,}'
      r'|upi\s*:?\s*\d{12}'
      '|(?:(?:on|at|dated)\\s+)?$_date(?:,?\\s*(?:at\\s+)?$_time)?'
      '|(?:at\\s+)?$_time'
      r'|(?:your\s+)?(?:av(?:ai)?l(?:able)?\.?\s*)?bal(?:ance)?\.?\s*(?:is\s*)?'
      '[:-]?\\s*$_money'
      r'|(?:via|using|thru|through)\s+upi'
      '|(?:$known|(?:[a-z&]+\\s+){0,3}bank)'
      ')){0,$_mostTails}[\\s.!]*\$';
}

/// Whether [text] is one completed-payment statement, and it says what
/// [facts] read: the same amount and direction.
bool isPlainAlert(String text, TransactionFacts facts, List<String> names) {
  final known = [for (final n in names) RegExp.escape(n)].join('|');
  final account =
      '(?:your\\s+)?(?:(?:savings|bank|$known)\\s+){0,2}'
      r'(?:a/c|acct|account)(?:\s*(?:no\.?\s*)?[x*.]*\d{3,})?';
  final tails = _tails(names);
  const moved = r'(?:\s+(?:has been|is|was))?\s+';
  final shapes = {
    '$_amount$moved'
            'debited\\s+from\\s+$account'
            '(?:,?\\s+(?:paid\\s+)?(?:to|by)\\s+$_name)?':
        Direction.debit,
    '$_amount$moved'
            'credited\\s+to\\s+$account'
            '(?:,?\\s+(?:from|by)\\s+$_name)?':
        Direction.credit,
    '(?:you(?:\\x27ve| have)?\\s+)?(?:paid|sent)\\s+$_amount\\s+to\\s+$_name':
        Direction.debit,
    '(?:you(?:\\x27ve| have)?\\s+)?received\\s+$_amount\\s+from\\s+$_name':
        Direction.credit,
    '$_name\\s+(?:has\\s+)?(?:paid|sent)\\s+you\\s+$_amount': Direction.credit,
  };
  final trimmed = text.trim();
  if (trimmed.length > _longestAlert) return false;
  return shapes.entries.any((shape) {
    if (facts.direction != shape.value) return false;
    final match = RegExp(
      '^${shape.key}$tails',
      caseSensitive: false,
    ).firstMatch(trimmed);
    return match != null &&
        Paise.tryParseRupees(match.namedGroup('amount')!) == facts.amount;
  });
}

final _transactionDate = RegExp(
  '\\b(?:on|dated|date(?:\\s+and\\s+time)?)\\s*[:-]?\\s*'
  r'(?:\d{4}-\d{2}-\d{2}'
  r'|\d{1,2}[-/. ]?(?:\d{1,2}(?=[-/.])|(?:jan|feb|mar|apr|may|jun|jul|aug|sep'
  r'|oct|nov|dec)[a-z]*)[-/., \x27]*\d{2,4}\b)',
  caseSensitive: false,
);

/// Whether a bank email says enough to count: the account, and a reference or
/// the day of the transaction.
bool isPlainEmail(String text, TransactionFacts facts) =>
    facts.accountLast4 != null &&
    (facts.reference != null || _transactionDate.hasMatch(text));
