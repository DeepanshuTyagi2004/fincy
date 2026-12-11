import 'merchants.dart' show cleanPayee;

/// Words (or word runs) in a payer's name that set an income category. Matched
/// on whole words of the cleaned, upper-case name. The parser keeps no message
/// text, so only the payer name is read.
const _incomePhrases = <String, List<List<String>>>{
  'refund': [
    ['REFUND'],
    ['REFUNDED'],
    ['REVERSAL'],
    ['REVERSED'],
  ],
  'interest': [
    ['INTEREST'],
    ['INT', 'PD'],
    ['INT', 'CR'],
    ['INT', 'CREDIT'],
  ],
  'cashback': [
    ['CASHBACK'],
    ['CASH', 'BACK'],
  ],
  'investment_returns': [
    ['DIVIDEND'],
    ['REDEMPTION'],
    ['MUTUAL', 'FUND'],
    ['MF', 'REDEMPTION'],
  ],
  'salary': [
    ['SALARY'],
    ['SAL', 'CR'],
    ['SAL', 'CREDIT'],
  ],
};

/// Words that make a payer name look like a company, whose credits are most
/// likely salary. Matched on the words of the upper-case name, before suffix
/// words such as PVT LTD are stripped.
const _companyWords = {
  'PVT',
  'LTD',
  'LIMITED',
  'LLP',
  'TECHNOLOGIES',
  'TECHNOLOGY',
  'SOLUTIONS',
  'SERVICES',
  'INDIA',
};

/// The income category a payer name names outright, or null. The longest
/// matching phrase wins; a tie across categories matches none.
String? incomeWordCategory(String counterparty) {
  final words = cleanPayee(counterparty).split(' ');
  String? best;
  var bestLength = 0;
  var tied = false;
  for (final MapEntry(key: category, value: phrases)
      in _incomePhrases.entries) {
    for (final phrase in phrases) {
      if (!_contains(words, phrase)) continue;
      if (phrase.length > bestLength) {
        best = category;
        bestLength = phrase.length;
        tied = false;
      } else if (phrase.length == bestLength && category != best) {
        tied = true;
      }
    }
  }
  return tied ? null : best;
}

bool _contains(List<String> words, List<String> phrase) {
  for (var i = 0; i + phrase.length <= words.length; i++) {
    var all = true;
    for (var j = 0; j < phrase.length && all; j++) {
      all = words[i + j] == phrase[j];
    }
    if (all) return true;
  }
  return false;
}

/// Whether [counterparty] looks like a company name.
bool looksLikeCompany(String counterparty) => counterparty
    .toUpperCase()
    .split(RegExp('[^A-Z]+'))
    .any(_companyWords.contains);
