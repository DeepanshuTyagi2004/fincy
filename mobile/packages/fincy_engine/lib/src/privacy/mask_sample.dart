import '../parse/bundle.dart';

/// Longest masked sample the server accepts.
const maxSampleLength = 500;

/// What a word that is not on the allow list becomes.
const maskedWord = 'Xxxx';

/// What a link, an email address and a UPI id become.
const maskedLink = '<link>';
const maskedEmail = '<email>';
const maskedUpiId = '<upi>';

/// The only words that survive masking (with bank names and months). A word
/// that could name a person or a shop does not belong here, and none may
/// contain `http` or `www`, which the server refuses.
const sampleWords = {
  'a', 'c', 'ac', 'acc', 'acct', 'account', 'card', 'bank', 'banking', //
  'netbanking', 'net', 'mobile', 'app', 'wallet', 'fastag', 'savings',
  'current', 'ending', 'linked', 'no', 'number', 'id', 'ref', 'refno',
  'reference', 'txn', 'transaction', 'trf', 'transfer', 'transferred',
  'debit', 'debited', 'credit', 'credited', 'dr', 'cr', 'sent', 'received',
  'paid', 'pay', 'payment', 'spent', 'withdrawn', 'withdrawal', 'deposit',
  'deposited', 'purchase', 'refund', 'refunded', 'reversed', 'reversal',
  'used', 'using', 'charge', 'charges', 'charged', 'fee', 'interest',
  'cashback', 'emi', 'loan', 'mandate', 'autopay', 'autodebit', 'auto',
  'rs', 'inr', 'rupee', 'rupees', 'amount', 'amt', 'balance', 'bal', 'avl',
  'avail', 'available', 'clear', 'total', 'limit', 'lmt', 'minimum', 'min',
  'due', 'outstanding', 'upi', 'vpa', 'imps', 'neft', 'rtgs', 'nach', 'ecs',
  'atm', 'pos', 'payee', 'beneficiary', 'merchant', 'info', 'date', 'time',
  'dt', 'am', 'pm', 'st', 'nd', 'rd', 'th', 'successful', 'successfully',
  'success', 'failed', 'declined', 'done', 'via', 'thru', 'through',
  'towards', 'to', 'from', 'of', 'at', 'on', 'in', 'by', 'for', 'with', 'and',
  'or', 'not', 'the', 'an', 'is', 'was', 'are', 'be', 'been', 'has', 'have',
  'will', 'if', 'it', 'this', 'your', 'you', 'ur', 'our', 'we', 'us', 'dear',
  'customer', 'user', 'sir', 'madam', 'sms', 'call', 'block', 'report',
  'dispute', 'helpline', 'visit', 'click', 'here', 'thank', 'thanks',
  'regards', 'team', 'never', 'do', 'dont', 'share', 'disclose', 'anyone',
  'otp', 'pin', 'cvv', 'password', 'immediately', 'link', 'email',
};

/// Kept only inside a date ([_dates]): several are also first names.
const sampleMonths = {
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'sept', //
  'oct', 'nov', 'dec', 'january', 'february', 'march', 'april', 'june',
  'july', 'august', 'september', 'october', 'november', 'december',
};

/// Short names banks call themselves that are no part of their registry name.
const sampleBankShortNames = {
  'hdfc', 'icici', 'sbi', 'axis', 'kotak', 'pnb', 'idfc', 'indusind', //
  'idbi', 'rbl', 'dbs', 'uco', 'iob', 'au',
};

/// Words of [sampleWords] and [sampleBankShortNames] that are also someone's
/// name or surname: each is kept only where `before` or `after` shows the
/// banking sense, and never right after a word that introduces a name.
final _alsoNames = <String, ({RegExp? before, RegExp? after})>{
  'will': (before: null, after: _ci(r'^\s+(?:be|not)\b')),
  'do': (before: null, after: _ci(r'^\s+(?:not|share|disclose)\b')),
  'an': (before: null, after: _ci(r'^\s+(?:amount|amt|otp)\b')),
  'min': (before: null, after: _ci(r'^[\s.]*(?:due|bal|balance|amt|amount)\b')),
  'bal': (
    before: _ci(
      r'\b(?:avl|avail|available|clear|total|min|a/?c|acct|account|ledger|'
      r'current)[\s.]*$',
    ),
    after: null,
  ),
  'date': (
    before: _ci(r'\b(?:due|txn|trans|transaction|value)[\s.]*$'),
    after: _ci(r'^\s*:'),
  ),
  'kotak': (before: null, after: _ci(r'^\s+(?:bank|mahindra)\b')),
  'au': (before: null, after: _ci(r'^\s+(?:bank|small)\b')),
};

RegExp _ci(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

final _nameComes = _ci(
  r'\b(?:to|from|by|dear)[\s.:,-]*(?:(?:mr|mrs|ms|m/s)\b[\s.]*)?$',
);

/// `Bal Rs.8200` behind a number or a full stop, where no name can sit: there
/// no other word comes before `Bal`.
final _noWordBefore = _ci(r'(?:^|[^\p{L}\s])\s*$');
final _amountNext = _ci(r'^[\s.:-]*(?:rs|inr|₹)');

/// Whether the name-like [word] at [start] of [text] is banking wording there.
bool _isBankingSense(String word, String text, int start) {
  final (:before, :after) = _alsoNames[word]!;
  final head = text.substring(0, start);
  final tail = text.substring(start + word.length);
  if (_nameComes.hasMatch(head)) return false;
  return (before?.hasMatch(head) ?? false) ||
      (after?.hasMatch(tail) ?? false) ||
      word == 'bal' &&
          _noWordBefore.hasMatch(head) &&
          _amountNext.hasMatch(tail);
}

/// The shapes a month name survives in: `05-Jun-26`, `5th June 2026`,
/// `05-Jun` and `Jun 05, 2026`.
final _dates = () {
  final month = '(?:${sampleMonths.join('|')})(?!\\p{L})';
  const day = r'(?<![\p{N}.,])\p{N}{1,2}(?:st|nd|rd|th)?';
  const year = r'(?:\p{N}{4}|\p{N}{2})(?!\p{N})';
  return _ci(
    "$day[ \\-/.']?$month[ \\-/.',]{0,2}$year|"
    '$day[-/]$month|'
    '(?<!\\p{L})$month[ \\-.]?\\p{N}{1,2}(?:st|nd|rd|th)?,? ?\\p{N}{4}'
    '(?!\\p{N})',
  );
}();

/// A warning not to share a code: the one place a transaction alert may say
/// "OTP". It holds no digit, so a code can never hide in it.
final _warning = RegExp(
  r"\b(?:(?:never|do not|don'?t|not to)\s+(?:share|disclose|reveal)|"
  r'never\s+(?:asks?|calls?)\s+(?:you\s+)?for)\b[^.!\n\d]{0,100}',
  caseSensitive: false,
);

/// Digits after a warning, in its sentence or right behind it, may be a code.
final _digitsAfter = RegExp(
  r'^(?:[^.!\n]*\p{N}|[^\p{L}]*\p{N})',
  unicode: true,
);

final _codeWording = RegExp(
  r'\botp\b|o\.t\.p|\botp\d|one[\s-]*time|\bpass\s*(?:code|word)\b|'
  r'\b(?:secret|verification|authentication|security|activation|'
  r'confirmation|login)\s+(?:code|pin|number)\b|\bcvv\b|\bm-?pin\b|'
  r'\blog(?:ged|ging)?[\s-]*(?:in|on)\b|\bsign(?:ed|ing)?[\s-]*in\b|ओटीपी',
  caseSensitive: false,
);

final _asksToConfirm = RegExp(
  r'\b(?:verify|verification|authenticate|authori[sz]e|code)\b',
  caseSensitive: false,
);

/// Words that say money already moved, not that it will ("to be debited").
final _moved = RegExp(
  r'(?<!\b(?:will|shall|would|can|could|may|might|to)\s+(?:be|get)[\s-]+'
  r'(?:[a-z]+[\s-]+){0,2})'
  r'\b(?:debited|credited|deducted|spent|withdrawn)\b',
  caseSensitive: false,
);

bool _isCodeOrLogin(String text, ParserBundle bundle) {
  if (bundle.otp.any((r) => r.hasMatch(text))) return true;
  final moved = _moved.hasMatch(text);
  // Without a completed payment a warning is no excuse for saying "OTP".
  final said = moved
      ? text.replaceAllMapped(
          _warning,
          (m) => _digitsAfter.hasMatch(text.substring(m.end)) ? m[0]! : ' ',
        )
      : text;
  return _codeWording.hasMatch(said) || !moved && _asksToConfirm.hasMatch(said);
}

final _address = RegExp(r'[^\s@＠]*[@＠][^\s@＠]*');
final _link = RegExp(
  r'(?:\b[a-z][a-z0-9+.-]*://|\bwww\.)\S*|'
  r'\b(?:[a-z0-9-]+\.)+(?:com|in|net|org|co|io|ly|me|gl|gd|to|cc|ai|info|biz|'
  r'app|link|xyz|site|online|top|page|bank|sbi)\b(?:/\S*)?',
  caseSensitive: false,
);

/// A placeholder, a word, a digit, or any other character.
final _token = RegExp(
  r'(<(?:link|email|upi)>)|([\p{L}\p{M}]+)|(\p{N})|([^])',
  unicode: true,
);
const _punctuation = ' \n.,:;-/()[]*\'"!?&%+=#_|₹';

final _xs = RegExp(r'^[xX]+$');

/// [text] of one bank message with everything personal taken out: every digit
/// becomes 0, links, emails and UPI ids become placeholders, and every word
/// not on the allow list becomes [maskedWord]. Null for an OTP or login
/// message, which must never leave the phone, and when nothing is left. Cut to
/// [maxSampleLength].
String? maskSample(
  String text, {
  required ParserBundle bundle,
  required Iterable<String> bankNames,
}) {
  if (_isCodeOrLogin(text, bundle)) return null;
  final clean = text
      .replaceAllMapped(
        _address,
        (m) => m[0]!.contains('.', m[0]!.indexOf(RegExp('[@＠]')))
            ? ' $maskedEmail '
            : ' $maskedUpiId ',
      )
      .replaceAll(_link, ' $maskedLink ');
  // Words of a bank's name survive only as part of the whole name: several
  // ("Utkarsh", "Saraswat") are also people's names.
  final names = [...bankNames]..sort((a, b) => b.length - a.length);
  final bankSpans = names.isEmpty
      ? const <RegExpMatch>[]
      : RegExp(
          '(?<!\\p{L})(?:${names.map(RegExp.escape).join('|')})(?!\\p{L})',
          caseSensitive: false,
          unicode: true,
        ).allMatches(clean).toList();
  final dateSpans = _dates.allMatches(clean).toList();
  bool inside(List<RegExpMatch> spans, Match m) =>
      spans.any((s) => m.start >= s.start && m.end <= s.end);
  final out = StringBuffer();
  for (final m in _token.allMatches(clean)) {
    final word = m[2];
    final String piece;
    if (m[1] != null) {
      piece = m[1]!;
    } else if (word != null) {
      final lower = word.toLowerCase();
      final listed =
          sampleWords.contains(lower) || sampleBankShortNames.contains(lower);
      final kept =
          listed &&
              (!_alsoNames.containsKey(lower) ||
                  _isBankingSense(lower, clean, m.start)) ||
          _xs.hasMatch(word) ||
          inside(bankSpans, m) ||
          sampleMonths.contains(lower) && inside(dateSpans, m);
      piece = kept ? word : maskedWord;
    } else if (m[3] != null) {
      piece = '0';
    } else {
      piece = _punctuation.contains(m[4]!) ? m[4]! : ' ';
    }
    out.write(piece);
  }
  var masked = out
      .toString()
      // No "word.word" or "://" is left, which the server reads as a link.
      .replaceAll(RegExp(r'\.(?=\p{L})', unicode: true), '. ')
      .replaceAll(':/', ': /')
      .replaceAll(RegExp('[ ]{2,}'), ' ')
      .trim();
  if (masked.length > maxSampleLength) {
    final cut = masked.lastIndexOf(' ', maxSampleLength);
    masked = masked.substring(0, cut > 0 ? cut : maxSampleLength).trimRight();
  }
  return masked.isEmpty ? null : masked;
}
