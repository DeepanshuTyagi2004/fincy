import 'package:fincy_engine/fincy_engine.dart';

/// Debug-only synthetic bank messages, in the formats the parser templates
/// accept. Every amount, payee, reference and VPA is made up. Reachable only
/// behind `kDebugMode`.

const _messageCount = 40;
const _spanDays = 41;
const _creditEvery = 8;
const _nonFinancialEvery = 10;
const _istOffset = Duration(hours: 5, minutes: 30);
const _minuteStep = 7;
const _minutesPerHour = 60;
const _refBase = 634500000000;
const _refStep = 7919;
const _amountStep = 5;
const _groupOfThree = 3;
const _groupOfTwo = 2;
const _hundred = 100;
const _recent = 3;

/// Number of debit message formats the samples cycle through.
const _debitFormats = 5;

/// Made-up helpline numbers shown in the sample bodies.
const _hdfcHelpline = '18002586161';
const _sbiHelpline = '1800111109';
const _iciciHelpline = '18002662';

/// IST hours of day at which the sample payments happen.
const _hours = [8, 9, 13, 19, 21, 12, 17, 10];

/// Whole-rupee amounts, from a chai to a grocery run.
const _amounts = [
  60,
  120,
  250,
  349,
  499,
  640,
  899,
  1499,
  2200,
  3150,
  5400,
  780,
];

const _payees = [
  'SWIGGY',
  'CHAI POINT',
  'BIGBASKET',
  'METRO CARDS',
  'CORNER PHARMACY',
  'BOOK NOOK',
  'FRESH MART',
  'CAB RIDES',
  'STREAMING CO',
  'FUEL STOP',
  'TIFFIN HOUSE',
  'GADGET HUB',
];

const _vpas = ['asha.s@okbank', 'ravi.k@okbank', 'meera.p@okbank'];

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Synthetic personal and non-financial messages, as in `sms.json`.
const _nonFinancial = [
  (
    'AD-HDFCBK',
    '123456 is your OTP for txn of Rs 500.00 at AMAZON on HDFC Bank card '
        'XX1234. Valid for 5 mins. Do not share OTP with anyone.',
  ),
  (
    'AD-HDFCBK',
    'Get Rs 500 cashback on your first UPI payment with HDFC Bank! T&C apply.',
  ),
  ('VM-SBIINB', 'Avl Bal in A/c X5678 is Rs 12,345.67 as on 05-12-26. -SBI'),
  ('+919876543210', 'Sent you Rs 500 for dinner'),
];

/// About 40 messages (debits, a few credits, a few non-financial) spread
/// across the six weeks before [nowUtc], newest first at index 0.
List<IncomingSms> sampleSms(DateTime nowUtc) {
  final out = <IncomingSms>[];
  var nonFinancial = 0;
  for (var i = 0; i < _messageCount; i++) {
    final at = _receivedAt(nowUtc, i);
    if (i % _nonFinancialEvery == _nonFinancialEvery - 1) {
      final (sender, body) =
          _nonFinancial[nonFinancial++ % _nonFinancial.length];
      out.add(IncomingSms(sender: sender, body: RawText(body), receivedAt: at));
      continue;
    }
    final ist = at.add(_istOffset);
    final amount = _amounts[(i * _amountStep) % _amounts.length];
    final payee = _payees[i % _payees.length];
    final ref = '${_refBase + i * _refStep}';
    final isCredit = i % _creditEvery == _creditEvery - 1;
    final (sender, body) = isCredit
        ? (
            'AD-HDFCBK',
            'Rs.${_inr(amount * _hundred)} credited to HDFC Bank A/c XX1234 '
                'on ${_dmy(ist, '-')} from VPA ${_vpas[i % _vpas.length]} '
                '(UPI $ref)',
          )
        : _debit(i, ist, _inr(amount), payee, ref);
    out.add(IncomingSms(sender: sender, body: RawText(body), receivedAt: at));
  }
  return out;
}

/// Message [i] of the spread, as a UTC instant that is never after [nowUtc].
DateTime _receivedAt(DateTime nowUtc, int i) {
  final daysAgo = i * _spanDays ~/ (_messageCount - 1);
  final ist = nowUtc.add(_istOffset);
  final wall = DateTime.utc(
    ist.year,
    ist.month,
    ist.day - daysAgo,
    _hours[i % _hours.length],
    (i * _minuteStep) % _minutesPerHour,
  );
  final at = wall.subtract(_istOffset);
  return at.isAfter(nowUtc)
      ? nowUtc.subtract(Duration(minutes: i + _recent))
      : at;
}

(String, String) _debit(
  int i,
  DateTime ist,
  String amount,
  String payee,
  String ref,
) => switch (i % _debitFormats) {
  0 => (
    'AD-HDFCBK',
    'Sent Rs.$amount\nFrom HDFC Bank A/C *1234\nTo $payee\n'
        'On ${_dmy(ist, '/')}\nRef $ref\nNot You?\n'
        'Call $_hdfcHelpline/SMS BLOCK UPI to 7308080808',
  ),
  1 => (
    'VM-SBIUPI',
    'Dear UPI user A/C X5678 debited by Rs $amount on date '
        '${_two(ist.day)}${_months[ist.month - 1]}${_two(ist.year % _hundred)} '
        'trf to $payee Refno $ref. If not u? call $_sbiHelpline. -SBI',
  ),
  2 => (
    'JD-ICICIT',
    'ICICI Bank Acct XX9012 debited for Rs $amount on '
        '${_two(ist.day)}-${_months[ist.month - 1]}-'
        '${_two(ist.year % _hundred)}; $payee credited. UPI:$ref. '
        'Call $_iciciHelpline for dispute. SMS BLOCK 9012 to 9215676766.',
  ),
  3 => (
    'AX-AXISBK',
    'INR $amount debited\nA/c no. XX3456\n${_dmy(ist, '-')}, '
        '${_two(ist.hour)}:${_two(ist.minute)}:00\nUPI/P2M/$ref/$payee\n'
        'Not you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank',
  ),
  _ => (
    'AD-HDFCBK',
    'Spent Rs.${amount.replaceAll(RegExp(r'\.00$'), '')} On HDFC Bank Card '
        '1234 At $payee On ${ist.year}-${_two(ist.month)}-${_two(ist.day)}:'
        '${_two(ist.hour)}:${_two(ist.minute)}:00. Not You? To Block+Reissue '
        'Call $_hdfcHelpline. Never share your OTP with anyone.',
  ),
};

String _two(int n) => n.toString().padLeft(2, '0');

/// dd-mm-yy (or dd/mm/yy) of an IST wall-clock time.
String _dmy(DateTime ist, String sep) =>
    '${_two(ist.day)}$sep${_two(ist.month)}$sep${_two(ist.year % _hundred)}';

/// Rupees with Indian digit grouping and ".00", e.g. 1,50,000.00.
String _inr(int rupees) {
  final digits = rupees.toString();
  final split = digits.length - _groupOfThree;
  final last = split > 0 ? digits.substring(split) : digits;
  final head = split > 0 ? digits.substring(0, split) : '';
  final groups = <String>[];
  for (var end = head.length; end > 0; end -= _groupOfTwo) {
    groups.insert(
      0,
      head.substring(end - _groupOfTwo < 0 ? 0 : end - _groupOfTwo, end),
    );
  }
  return '${[...groups, last].join(',')}.00';
}
