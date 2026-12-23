import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';

/// What a `strict` source must say before a generic reading of it counts by
/// itself: many of the newly listed apps and bank domains send offers and
/// requests beside their alerts, so only a plain alert is trusted. Anything
/// else, and anything in doubt, is held for the user, never dropped.

const _amount = r'(?:₹|rs\.?|inr)\s*(?<amount>\d[\d,]*(?:\.\d{1,2})?)';
const _money = r'(?:₹|rs\.?|inr)\s*-?\d[\d,]*(?:\.\d{1,2})?';

/// Words that carry a sentence on ("last month", "worth", "in 5 minutes") or
/// put it in doubt ("yesterday", "request", "reward"): none is part of a name.
const _noName =
    r'(?!(?:in|on|at|to|from|for|of|is|was|will|your|you|if|when|after|worth'
    r'|last|next|today|tonight|now|and|via|using|thru|through|ref|upi|rs|inr'
    r'|yesterday|tomorrow|ago|days?|week|month|year|earlier|again|soon|by|this'
    r'|that|with|our|their|here|not|never|could|would|can|might|be|been|have'
    r'|request|requested|pending|processing|awaiting|failed|declined|reversed'
    r'|due|emi|loan|offer|rewards?|cashback|voucher|coupon|points|bonus|festive'
    r'|season|instantly|win|won|claim|apply|accept|approve|verify|click|get'
    r'|free|limit|pay|collect)(?![\w@.]))';

/// A name: a few words with no sentence break and none of [_noName].
const _word =
    '$_noName'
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
      '|(?:$known|(?:$_noName[a-z&]+\\s+){0,3}bank)'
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
    // A payee may end in "Pay" ("Amazon Pay"), which no other name does.
    '(?:you(?:\\x27ve| have)?\\s+)?(?:paid|sent)\\s+$_amount\\s+to\\s+$_name'
            '(?:\\s+pay(?![^\\s.,;!]))?':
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

/// An offer, a reminder, a summary or money not moved yet.
final _doubt = RegExp(
  r'\b(?:emi|loan|offers?|cashback|rewards?|voucher|coupon|eligible|apply'
  r'|claim|win|won|enroll?|pre-?approved|instantly|festive|season'
  r'|convert (?:it|your|this|now|to)|avail (?:now|it|this|the)'
  r'|clearing|cheque|chq|pending|processing|requested|request|reminder'
  r'|scheduled|overdue|yesterday|tomorrow|ago|so far|summary'
  r'|(?:will|shall|can) be|(?:is|amount|payment|bill) due|due (?:on|date|by)'
  r'|statement (?:date|period|for|is|generated)|total spends?'
  r'|(?:this|last|next) (?:week|month|year)'
  r'|in (?:january|february|march|april|may|june|july|august|september'
  r'|october|november|december))\b',
  caseSensitive: false,
);

const _month =
    r'(?<month>jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?'
    r'|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?'
    r'|dec(?:ember)?)\b';

/// A year after a written month and day, never the hour of a time after them.
const _writtenYear = r'(?<year>\d{4}|\d{2})(?![\d:]|\.\d| ?[ap]\.?m)';

/// The ways a message writes a day. A number pair with no year counts only
/// after "on" or "dated": "24/7" is no date. No gap is unbounded.
final _dates = [
  RegExp(r'\b(?<year>\d{4})-(?<number>\d{2})-(?<day>\d{2})\b'),
  RegExp(
    r'(?<![\d./-])(?<day>\d{1,2})[-/.](?<number>\d{1,2})[-/.]'
    r'(?<year>\d{4}|\d{2})(?![\d/-])',
  ),
  RegExp(
    r'\b(?:on|dated) (?<day>\d{1,2})[-/](?<number>\d{1,2})(?![\d./-])',
    caseSensitive: false,
  ),
  RegExp(
    '(?<!\\d)(?<day>\\d{1,2})(?:st|nd|rd|th)?[- ]?$_month'
    "(?:[- ,']{0,2}$_writtenYear)?",
    caseSensitive: false,
  ),
  RegExp(
    '\\b$_month (?<day>\\d{1,2})(?!\\d)(?:st|nd|rd|th)?'
    "(?:[- ,']{1,3}$_writtenYear)?",
    caseSensitive: false,
  ),
];

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

/// Whether each day [text] quotes is the IST day of [at] or the day before.
/// An older or later one tells of another time than the alert's.
bool _datesAreNow(String text, DateTime at) {
  return _dates.every(
    (pattern) => pattern.allMatches(text).every((m) => _isNow(m, at)),
  );
}

/// Whether [m], a match of one of [_dates], is the IST day of [at] or the day
/// before.
bool _isNow(RegExpMatch m, DateTime at) {
  final ist = istWallClock(at);
  final today = DateTime.utc(ist.year, ist.month, ist.day);
  String? group(String name) =>
      m.groupNames.contains(name) ? m.namedGroup(name) : null;
  final written = group('month');
  final month = written == null
      ? int.parse(group('number')!)
      : _months.indexOf(written.substring(0, 3).toLowerCase()) + 1;
  final year = group('year');
  return [today, today.subtract(const Duration(days: 1))].any(
    (d) =>
        d.day == int.parse(group('day')!) &&
        d.month == month &&
        // As many digits as the message wrote: 1926 is not 2026.
        (year == null || '${d.year}'.endsWith(year)),
  );
}

/// What stands before a date that is the transaction's: "Transaction date",
/// "Date of payment", "Transaction done on", or "Date" at the start of a line.
final _dateLabel = RegExp(
  r'(?:\b(?:transaction|txn|payment|purchase|debit|credit|value|posting)'
  r' (?:date|(?:(?:done|made|dated) )?on)'
  r'|\bdate of (?:the )?(?:transaction|txn|payment|purchase|debit|credit)'
  r'|^date)\b(?: ?(?:&|and|/) ?time)?(?: (?:is|was))?'
  r'[ \t\r\n]{0,5}[:-]?[ \t\r\n]{0,5}',
  caseSensitive: false,
  multiLine: true,
);

/// A day with no year right after a [_dateLabel], which needs no "on".
final _bareDate = RegExp(
  r'(?<day>\d{1,2})[-/](?<number>\d{1,2})(?![\d/-]|\.\d)',
);

/// Whether each date [text] labels as the transaction's is the IST day of [at]
/// or the day before. Any other date ("RBI circular dated") is not looked at.
bool _labelledDatesAreNow(String text, DateTime at) => _dateLabel
    .allMatches(text)
    .every(
      (label) => [..._dates, _bareDate].every((pattern) {
        final m = pattern.matchAsPrefix(text, label.end);
        return m == null || _isNow(m as RegExpMatch, at);
      }),
    );

/// What a title may say beside a plain alert, besides the app's and bank's
/// names. Any other word (an offer, a question, "processing") holds it.
const _titleWords = {
  'a', 'account', 'acct', 'alert', 'alerts', 'amount', 'bank', 'c', //
  'complete', 'completed', 'credit', 'credited', 'customer', 'dear', 'debit',
  'debited', 'done', 'from', 'fund', 'funds', 'inr', 'money', 'of', 'on',
  'paid', 'payment', 'received', 'rs', 'sent', 'success', 'successful',
  'successfully', 'to', 'transaction', 'transfer', 'txn', 'upi', 'x', 'xx',
  'xxx', 'xxxx', 'you', 'your',
};

final _words = RegExp('[a-z]+');

bool _plainTitle(String title, TransactionFacts facts, List<String> names) {
  if (title.isEmpty || isPlainAlert(title, facts, names)) return true;
  if (title.length > _longestAlert || title.contains('?')) return false;
  final known = {
    ..._titleWords,
    for (final n in [...names, facts.counterparty?.value ?? ''])
      ..._words.allMatches(n.toLowerCase()).map((m) => m[0]!),
  };
  return _words
      .allMatches(title.toLowerCase())
      .every((m) => known.contains(m[0]));
}

/// Whether a notification is one completed-payment alert of its own day, with
/// nothing in its title or body that puts it in doubt. With no body, the title
/// is read as the alert.
bool isPlainNotification(
  String title,
  String body,
  TransactionFacts facts,
  List<String> names,
) {
  final text = '$title\n$body';
  return !_doubt.hasMatch(text) &&
      _datesAreNow(text, facts.occurredAt) &&
      (body.trim().isEmpty
          ? isPlainAlert(title, facts, names)
          : isPlainAlert(body, facts, names) &&
                _plainTitle(title.trim(), facts, names));
}

/// Where one sentence of a mail ends and the next begins: a blank line, or a
/// stop before a capital that no short form ("no.", "A/c.") wrote. Only the
/// last of several stops is matched: matching the run is quadratic.
final _sentenceEnd = RegExp(
  r'\n[ \t\r]{0,20}\n'
  r'|(?<!\b(?:rs|no|ref|acct|a/c|dr|mr|mrs|ms|st|txn|avl|bal))'
  r'[.!?](?=[ \t\r\n]{1,3}[A-Z"(])',
  caseSensitive: false,
);

/// The offers, and the money that is not cleared yet, that hold a mail wherever
/// they stand, footer or not.
final _holdsAnywhere = RegExp(
  r'\b(?:emi|loan|pre-?approved|eligible|convert (?:it|your|this|now|to)'
  r'|avail (?:now|it|this|the)'
  r'|subject to (?:[a-z]{1,15} ){0,3}(?:clearing|clearance|reali[sz]ation)'
  r'|(?:cheque|chq) (?:clearing|clearance|reali[sz]ation))\b',
  caseSensitive: false,
);

/// What stands right before the amount when it is only promised: "Get Rs 500
/// credited to your account".
final _invites = RegExp(
  r'\b(?:get|earn|grab|unlock|(?:will|can|to)\s+receive)\b[^.!?]{0,30}$',
  caseSensitive: false,
);

/// A subject that is not an alert's.
final _notAnAlert = RegExp(
  r'\b(?:offers?|reminder|statement)\b',
  caseSensitive: false,
);

final _quoted = RegExp(_amount, caseSensitive: false);

/// Whether a bank email says enough to count: the account, and the day of the
/// transaction or a reference. The sentence that holds the amount, and all
/// before it, must be free of doubt, and a day in that sentence, or labelled as
/// the transaction's anywhere, must be the alert's own. What follows is footer,
/// where only an offer or uncleared money holds it.
bool isPlainEmail(String subject, String body, TransactionFacts facts) {
  if (facts.accountLast4 == null || _notAnAlert.hasMatch(subject)) return false;
  final text = '$subject\n\n$body';
  final amount = _quoted
      .allMatches(text, subject.length)
      .followedBy(_quoted.allMatches(subject))
      .where(
        (m) => Paise.tryParseRupees(m.namedGroup('amount')!) == facts.amount,
      )
      .firstOrNull;
  if (amount == null) return false;
  var start = 0;
  var end = text.length;
  for (final stop in _sentenceEnd.allMatches(text)) {
    if (stop.end <= amount.start) {
      start = stop.end;
    } else if (stop.start >= amount.end) {
      end = stop.start;
      break;
    }
  }
  final sentence = text.substring(start, end);
  return !_doubt.hasMatch(text.substring(0, end)) &&
      !_invites.hasMatch(text.substring(start, amount.start)) &&
      !_holdsAnywhere.hasMatch(text.substring(end)) &&
      (facts.reference != null ||
          _dates.any((pattern) => pattern.hasMatch(sentence))) &&
      _datesAreNow(sentence, facts.occurredAt) &&
      _labelledDatesAreNow(text, facts.occurredAt);
}
