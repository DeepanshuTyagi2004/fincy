import '../domain/counterparty.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../parse/bundle.dart';
import '../parse/generic.dart';

/// One row read from a bank statement. Holds a payee read from statement
/// text, so it is a plain class: no `toString` or `==` that could print it.
final class StatementRow {
  const StatementRow({
    required this.day,
    required this.amount,
    required this.direction,
    required this.balance,
    required this.payee,
    required this.reference,
    required this.positionInDay,
    this.notCash = false,
  });

  /// The IST calendar day, as UTC midnight of that IST date.
  final DateTime day;
  final Paise amount;
  final Direction direction;
  final Paise balance;
  final CounterpartyName? payee;
  final String? reference;

  /// 0-based order among the statement's rows of [day] (the anchor row and
  /// unreadable rows count, so the number does not move with a misread).
  final int positionInDay;

  /// Its narration names a card purchase, mandate, cheque, loan instalment
  /// or transfer: never cash from a machine.
  final bool notCash;
}

/// What [readStatement] found in a statement's text.
final class StatementReading {
  const StatementReading({
    required this.bankId,
    required this.accountLast4,
    required this.from,
    required this.to,
    required this.rows,
    required this.unreadable,
  });

  /// The bundle bank named in the header, or null.
  final String? bankId;
  final String? accountLast4;

  /// The first and last row's day.
  final DateTime? from;
  final DateTime? to;

  /// Rows that passed the balance check.
  final List<StatementRow> rows;

  /// Rows that failed it (the anchor row is not counted).
  final int unreadable;

  /// Whether at least half of the rows checked out (spec: below half the
  /// import stops).
  bool get readable => rows.isNotEmpty && rows.length >= unreadable;
}

const _months = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];

// Day first only, as Indian banks print it. The guards keep a date out of a
// longer number.
final _numericDate = RegExp(
  r'(?<![\d/-])(\d{1,2})[/-](\d{1,2})[/-](\d{4}|\d{2})(?![\d/-])',
);
final _namedDate = RegExp(
  r'(?<![\d/-])(\d{1,2})[ -]([A-Za-z]{3})[ -](\d{4}|\d{2})(?!\d)',
);
// A sign, the figure, then a mark joined to it, bare or bracketed.
final _amountToken = RegExp(
  r'^([+-])?(\d[\d,]*\.\d{2})(?:\((cr|dr)\.?\)|(cr|dr))?$',
  caseSensitive: false,
);
final _markToken = RegExp(
  r'^(?:\((cr|dr)\.?\)|(cr|dr))$',
  caseSensitive: false,
);

/// What a statement prints in an empty debit or credit column.
final _dashToken = RegExp(r'^(?:-+|–|—)$');

/// A token that holds a figure, readable or not.
final _figure = RegExp(r'\d\.\d{2}(?!\d)');
final _footer = RegExp(
  r'^\W*(?:page\s+\d+(?:\s+of\s+\d+)?|.*end of statement.*)\W*$',
  caseSensitive: false,
);
final _openingBalance = RegExp(r'opening\s+balance', caseSensitive: false);
final _whitespace = RegExp(r'\s+');
final _fullAccount = RegExp(
  r'account\s*(?:no\.?|number)?\s*:?\s*[x*]*(\d{7,})',
  caseSensitive: false,
);

final class _Amount {
  const _Amount(this.value, this.mark, {this.minus = false});
  final Paise value;
  final String? mark;

  /// Printed with a minus sign.
  final bool minus;

  /// The amount read as a balance: a minus sign, or with [signed] a Dr, is
  /// money owed (an overdraft).
  Paise asBalance({required bool signed}) =>
      minus || signed && mark == 'dr' ? Paise(-value.value) : value;
}

final class _RawRow {
  _RawRow(this.day, this.amounts, String text) : text = StringBuffer(text);
  final DateTime day;
  final List<_Amount> amounts;
  final StringBuffer text;
}

/// [text] starts with a date: its day and the text after it.
({DateTime day, String rest})? _leadingDate(String text) {
  for (final (pattern, named) in [(_numericDate, false), (_namedDate, true)]) {
    final m = pattern.firstMatch(text);
    if (m == null || text.substring(0, m.start).trim().isNotEmpty) continue;
    final day = _toDay(m, named: named);
    if (day != null) return (day: day, rest: text.substring(m.end));
  }
  return null;
}

DateTime? _toDay(RegExpMatch m, {required bool named}) {
  final d = int.parse(m[1]!);
  final month = named
      ? _months.indexOf(m[2]!.toLowerCase()) + 1
      : int.parse(m[2]!);
  final y = int.parse(m[3]!);
  final year = y < 100 ? 2000 + y : y;
  final day = DateTime.utc(year, month, d);
  // DateTime rolls 31 Feb into March; a real date keeps its month and day.
  return month >= 1 && day.month == month && day.day == d ? day : null;
}

/// The amounts closing [text] (each with an optional Cr/Dr) and what is left.
({List<_Amount> amounts, String rest}) _splitAmounts(String text) {
  final tokens = text.trim().split(_whitespace);
  final amounts = <_Amount>[];
  String? pending;
  var end = tokens.length;
  while (end > 0) {
    final token = tokens[end - 1];
    final mark = _markToken.firstMatch(token);
    if (mark != null) {
      pending = (mark[1] ?? mark[2])!.toLowerCase();
    } else if (!_dashToken.hasMatch(token)) {
      final m = _amountToken.firstMatch(token);
      final value = m == null ? null : Paise.tryParseRupees(m[2]!);
      if (value == null) break;
      final sign = m![1];
      final printed = (m[3] ?? m[4])?.toLowerCase() ?? pending;
      amounts.add(
        _Amount(
          value,
          printed ??
              switch (sign) {
                '-' => 'dr',
                '+' => 'cr',
                _ => null,
              },
          minus: sign == '-',
        ),
      );
      pending = null;
    }
    end--;
  }
  return (amounts: amounts.reversed.toList(), rest: tokens.take(end).join(' '));
}

/// How many words of [text] hold a figure.
int _figures(String text) =>
    text.split(_whitespace).where(_figure.hasMatch).length;

String _withoutDates(String text) =>
    text.replaceAll(_numericDate, ' ').replaceAll(_namedDate, ' ');

/// Reads bank statement text (one string per PDF page) into rows, checking
/// each against the running balance. Never throws; text that does not look
/// like a statement gives no rows.
StatementReading readStatement(List<String> pages, ParserBundle bundle) {
  final header = StringBuffer();
  final raws = <_RawRow>[];
  _Amount? opening;
  for (final page in pages) {
    _RawRow? current;
    for (final line in page.split('\n')) {
      final text = line.trim();
      if (text.isEmpty || _footer.hasMatch(text)) continue;
      final dated = _leadingDate(text);
      final split = _splitAmounts(dated?.rest ?? text);
      if (raws.every((r) => r.amounts.length < 2) &&
          opening == null &&
          _openingBalance.hasMatch(text) &&
          split.amounts.length == 1) {
        opening = split.amounts.single;
      } else if (dated != null && split.amounts.length >= 2) {
        current = _RawRow(dated.day, split.amounts, split.rest);
        raws.add(current);
      } else if (dated != null && _figures(dated.rest) >= 2) {
        // A row with a figure that cannot be read: kept, so it is counted as
        // unreadable and not lost.
        current = _RawRow(dated.day, split.amounts, dated.rest);
        raws.add(current);
      } else if (current != null) {
        current.text
          ..write(' ')
          ..write(text);
      } else if (raws.isEmpty) {
        header
          ..write(text)
          ..write('\n');
      }
    }
  }
  // A newest-first statement reads backwards, and the mark after a balance is
  // its sign on an overdraft but the row's type on some statements: try each
  // and keep the one that checks out most rows (a tie keeps the first).
  final reversed = raws.reversed.toList();
  final best = [
    for (final signed in [true, false]) ...[
      _check(raws, opening, signed: signed),
      _check(reversed, null, signed: signed),
    ],
  ].reduce((a, b) => b.rows.length > a.rows.length ? b : a);
  final rows = best.rows;
  return StatementReading(
    bankId: _bankIn(header.toString(), bundle),
    accountLast4: _accountIn(header.toString()),
    from: rows.isEmpty ? null : rows.first.day,
    to: rows.isEmpty ? null : rows.last.day,
    rows: rows,
    unreadable: best.unreadable,
  );
}

/// Checks [raws], oldest first, against the running balance.
({List<StatementRow> rows, int unreadable}) _check(
  List<_RawRow> raws,
  _Amount? opening, {
  required bool signed,
}) {
  final rows = <StatementRow>[];
  final perDay = <DateTime, int>{};
  var unreadable = 0;
  var previous = opening?.asBalance(signed: signed);
  for (final raw in raws) {
    final position = perDay.update(raw.day, (n) => n + 1, ifAbsent: () => 0);
    if (raw.amounts.length < 2) {
      unreadable++;
      // Its closing balance, when that much was read, carries the chain on.
      if (raw.amounts.isNotEmpty) {
        previous = raw.amounts.single.asBalance(signed: signed);
      }
      continue;
    }
    final balance = raw.amounts.last.asBalance(signed: signed);
    final others = raw.amounts.take(raw.amounts.length - 1);
    Paise? amount;
    Direction? direction;
    if (previous == null) {
      // No opening balance: only a Dr/Cr marker tells the first row's
      // direction, otherwise it is just the anchor.
      for (final a in others) {
        if (a.mark == null) continue;
        amount = a.value;
        direction = a.mark == 'cr' ? Direction.credit : Direction.debit;
        break;
      }
    } else {
      final change = balance.value - previous.value;
      direction = change > 0 ? Direction.credit : Direction.debit;
      amount = Paise(change.abs());
      // The amount's own mark must not say the opposite of the balances.
      final against = direction == Direction.credit ? 'dr' : 'cr';
      if (change == 0 ||
          !others.any((a) => a.value == amount && a.mark != against)) {
        amount = null;
        unreadable++;
      }
    }
    previous = balance;
    if (amount == null || direction == null) continue;
    final text = _withoutDates(raw.text.toString());
    rows.add(
      StatementRow(
        day: raw.day,
        amount: amount,
        direction: direction,
        balance: balance,
        payee: _upiPayee(text) ?? payeeIn(text),
        reference: referenceIn(text),
        positionInDay: position,
        notCash: _notCashNarration.hasMatch(text.trim()),
      ),
    );
  }
  return (rows: rows, unreadable: unreadable);
}

final _notCashNarration = RegExp(
  r'^(?:POS|ACH|CHQ|EMI|NEFT)\b',
  caseSensitive: false,
);

// "UPI/DR/412345678901/NAME/BANK/id/note" and "UPI-NAME-id-...": the name is
// the segment after the optional CR/DR and reference number.
final _upiNarration = RegExp(
  r'^UPI[/-](?:(?:cr|dr)/)?(?:\d+/)?([^/-]*)',
  caseSensitive: false,
);

CounterpartyName? _upiPayee(String text) =>
    payeeNameFrom(_upiNarration.firstMatch(text.trim())?.group(1));

/// The listed bank whose name the header holds, longest name first so "State
/// Bank of India" wins over "Bank of India".
String? _bankIn(String header, ParserBundle bundle) {
  final lower = header.toLowerCase();
  final banks = [...bundle.banks]
    ..sort((a, b) => b.name.length.compareTo(a.name.length));
  for (final bank in banks) {
    final name = RegExp.escape(bank.name.toLowerCase());
    if (RegExp('(?<![a-z])$name(?![a-z])').hasMatch(lower)) return bank.id;
  }
  return null;
}

String? _accountIn(String header) {
  // "Account No : XXXX1234": the generic pattern does not take the colon.
  final flat = header.replaceAll(':', ' ');
  final masked = accountLast4In(flat);
  if (masked != null) return masked;
  final full = _fullAccount.firstMatch(flat)?.group(1);
  return full?.substring(full.length - 4);
}
