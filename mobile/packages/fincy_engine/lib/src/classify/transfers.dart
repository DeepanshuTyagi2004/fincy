import '../domain/accounts.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../parse/bundle.dart';
import 'merchants.dart';

/// Two own-account legs must be this close in time to pair without a shared
/// reference.
const transferPairWindow = Duration(minutes: 30);

/// Why a transaction is a transfer and not spending or income.
enum TransferKind {
  /// A debit and a credit between two of the user's own accounts.
  pair,

  /// The other party is the user (matched by name).
  ownName,

  /// A credit-card bill payment.
  cardBill,

  /// The user marked it. Set by the pipeline, never by [findTransfers].
  user,
}

/// What [findTransfers] needs to know about one transaction.
final class TransferTxn {
  const TransferTxn({
    required this.id,
    required this.amount,
    required this.direction,
    required this.at,
    required this.bank,
    this.account,
    this.counterparty,
    this.upiId,
    this.reference,
    this.kind = TemplateKind.payment,
    this.merchant = false,
  });

  final int id;
  final Paise amount;
  final Direction direction;
  final DateTime at;
  final String bank;
  final String? account;
  final String? counterparty;
  final String? upiId;
  final String? reference;
  final TemplateKind kind;

  /// The other party is a known merchant.
  final bool merchant;
}

/// A transfer verdict. [linkedId] is the other leg of a [TransferKind.pair].
final class TransferMark {
  const TransferMark(this.kind, {this.linkedId});

  final TransferKind kind;
  final int? linkedId;
}

const _titles = {'MR', 'MRS', 'MS', 'SHRI', 'SMT', 'DR'};

List<String> _tokens(String name) => name
    .toUpperCase()
    .split(RegExp(r'[^A-Z]+'))
    .where((t) => t.isNotEmpty && !_titles.contains(t))
    .toList();

/// True when [payee] is the user. Needs 2+ name tokens of 3+ letters. The
/// user's first token must equal a payee word, and a later payee word must
/// then cut the user's last token short (`DEEPANSHU TY`, 2 letters or more) or
/// equal a later user token. Middle names may be present or missing.
bool nameMatches(String userName, String payee) {
  final mine = _tokens(userName).where((t) => t.length >= 3).toList();
  if (mine.length < 2) return false;
  final theirs = _tokens(payee);
  final start = theirs.indexOf(mine.first);
  if (start < 0) return false;
  return theirs
      .skip(start + 1)
      .any(
        (w) =>
            w.length >= 2 &&
            (mine.last.startsWith(w) || mine.skip(1).contains(w)),
      );
}

/// Finds the transactions that move money between the user's own pockets.
/// A transaction gets one mark; card bill beats pair beats own name.
Map<int, TransferMark> findTransfers(
  List<TransferTxn> txns, {
  String? userName,
  required MerchantDirectory merchants,
}) {
  final marks = <int, TransferMark>{};
  for (final t in txns) {
    final bill =
        t.direction == Direction.debit &&
        merchants
                .match(counterparty: t.counterparty, upiId: t.upiId)
                ?.transfer ==
            'cardBill';
    if (t.kind == TemplateKind.cardPayment || bill) {
      marks[t.id] = const TransferMark(TransferKind.cardBill);
    }
  }
  _pair(txns, marks);
  if (userName != null) {
    for (final t in txns) {
      final who = t.counterparty;
      if (marks.containsKey(t.id) || t.merchant || who == null) continue;
      if (t.direction == Direction.unknown) continue;
      if (nameMatches(userName, who)) {
        marks[t.id] = const TransferMark(TransferKind.ownName);
      }
    }
  }
  return marks;
}

bool _sameReference(TransferTxn debit, TransferTxn credit) =>
    debit.reference != null && debit.reference == credit.reference;

bool _linked(TransferTxn debit, TransferTxn credit) {
  if (debit.amount != credit.amount) return false;
  if (debit.account == null || credit.account == null) return false;
  if (sameAccount(debit.account, credit.account)) return false;
  return _sameReference(debit, credit) ||
      debit.at.difference(credit.at).abs() <= transferPairWindow;
}

/// Shared reference first, then the smaller time gap, then lower ids.
int _byStrength((TransferTxn, TransferTxn) a, (TransferTxn, TransferTxn) b) {
  final ref =
      (_sameReference(b.$1, b.$2) ? 1 : 0) -
      (_sameReference(a.$1, a.$2) ? 1 : 0);
  if (ref != 0) return ref;
  final gap = a.$1.at
      .difference(a.$2.at)
      .abs()
      .compareTo(b.$1.at.difference(b.$2.at).abs());
  if (gap != 0) return gap;
  final debit = a.$1.id.compareTo(b.$1.id);
  return debit != 0 ? debit : a.$2.id.compareTo(b.$2.id);
}

void _pair(List<TransferTxn> txns, Map<int, TransferMark> marks) {
  final free = txns.where((t) => !marks.containsKey(t.id)).toList();
  final debits = free.where(
    (t) => t.direction == Direction.debit && !t.merchant,
  );
  final credits = free.where((t) => t.direction == Direction.credit);
  final candidates = <(TransferTxn, TransferTxn)>[
    for (final d in debits)
      for (final c in credits)
        if (_linked(d, c)) (d, c),
  ]..sort(_byStrength);
  for (final (d, c) in candidates) {
    if (marks.containsKey(d.id) || marks.containsKey(c.id)) continue;
    marks[d.id] = TransferMark(TransferKind.pair, linkedId: c.id);
    marks[c.id] = TransferMark(TransferKind.pair, linkedId: d.id);
  }
}
