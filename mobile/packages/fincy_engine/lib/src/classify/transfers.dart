import '../domain/accounts.dart';
import '../domain/money.dart';
import '../domain/transaction.dart';
import '../parse/bundle.dart';
import '../reconcile/payee.dart';
import 'merchants.dart';

/// Two own-account legs must be this close in time to pair without a shared
/// reference.
const transferPairWindow = Duration(minutes: 30);

/// How long before its receipt the bank debit of a card bill may lie, and how
/// long after it (the bank's own message can come second).
const cardBillWindow = Duration(days: 3);
const cardBillAfterReceipt = Duration(hours: 1);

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
    this.merchant,
    this.byCard = false,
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

  /// The merchant the other party is, if known. The caller matches it once
  /// per payee, so [findTransfers] never searches the directory itself.
  final Merchant? merchant;

  /// Paid with a card, so it cannot itself be paying a card's bill.
  final bool byCard;
}

/// A transfer verdict. [linkedId] is the other leg of a [TransferKind.pair].
final class TransferMark {
  const TransferMark(this.kind, {this.linkedId});

  final TransferKind kind;
  final int? linkedId;
}

const _titles = {'MR', 'MRS', 'MS', 'SHRI', 'SMT', 'DR'};

final _notLetters = RegExp(r'[^A-Z]+');

List<String> _tokens(String name) => name
    .toUpperCase()
    .split(_notLetters)
    .where((t) => t.isNotEmpty && !_titles.contains(t))
    .toList();

/// True when [payee] is the user. Needs 2+ name tokens of 3+ letters. The
/// user's first token must equal a payee word, and a later payee word must
/// then be the user's last token or cut it short (`DEEPANSHU TY`, 2 letters or
/// more). A middle name may be present or missing, but never stands in for the
/// surname (`RAVI KUMAR` is not Ravi Kumar Singh).
bool nameMatches(String userName, String payee) =>
    _matchesTokens(_userTokens(userName), payee);

List<String> _userTokens(String userName) =>
    _tokens(userName).where((t) => t.length >= 3).toList();

bool _matchesTokens(List<String> mine, String payee) {
  if (mine.length < 2) return false;
  final theirs = _tokens(payee);
  final start = theirs.indexOf(mine.first);
  if (start < 0) return false;
  return theirs
      .skip(start + 1)
      .any((w) => w.length >= 2 && mine.last.startsWith(w));
}

/// Finds the transactions that move money between the user's own pockets.
/// A transaction gets one mark; card bill beats pair beats own name.
Map<int, TransferMark> findTransfers(
  List<TransferTxn> txns, {
  String? userName,
}) {
  final marks = <int, TransferMark>{};
  final mine = userName == null ? const <String>[] : _userTokens(userName);
  for (final t in txns) {
    final bill =
        t.direction == Direction.debit && t.merchant?.transfer == 'cardBill';
    if (t.kind == TemplateKind.cardPayment || bill) {
      marks[t.id] = const TransferMark(TransferKind.cardBill);
    }
  }
  _pair(txns, marks, mine);
  _claimBills(txns, marks);
  if (userName != null) {
    for (final t in txns) {
      final who = t.counterparty;
      if (marks.containsKey(t.id) || t.merchant != null || who == null) {
        continue;
      }
      if (t.direction == Direction.unknown) continue;
      if (_matchesTokens(mine, who)) {
        marks[t.id] = const TransferMark(TransferKind.ownName);
      }
    }
  }
  return marks;
}

bool _sameReference(TransferTxn debit, TransferTxn credit) =>
    debit.reference != null && debit.reference == credit.reference;

/// Whether [t] names the user: by name, or by a UPI handle holding their
/// first name.
bool _namesUser(List<String> mine, TransferTxn t) {
  if (mine.isEmpty) return false;
  final who = t.counterparty;
  if (who != null && _matchesTokens(mine, who)) return true;
  final handle = t.upiId?.split('@').first.toUpperCase();
  return handle != null &&
      handle.replaceAll(_notLetters, '').contains(mine.first);
}

/// Whether the two legs name two different parties, neither of them the user:
/// then they are two payments, not one transfer (#208).
bool _namesDiffer(TransferTxn debit, TransferTxn credit, List<String> mine) =>
    !_namesUser(mine, debit) &&
    !_namesUser(mine, credit) &&
    differentParties(
      (name: debit.counterparty, upi: debit.upiId),
      (name: credit.counterparty, upi: credit.upiId),
      banks: {debit.bank.toLowerCase(), credit.bank.toLowerCase()},
    );

bool _linked(TransferTxn debit, TransferTxn credit, List<String> mine) {
  if (debit.amount != credit.amount) return false;
  if (debit.account == null || credit.account == null) return false;
  if (sameAccount(debit.account, credit.account)) return false;
  return _sameReference(debit, credit) ||
      debit.at.difference(credit.at).abs() <= transferPairWindow &&
          !_namesDiffer(debit, credit, mine);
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

void _pair(
  List<TransferTxn> txns,
  Map<int, TransferMark> marks,
  List<String> mine,
) {
  final free = txns.where((t) => !marks.containsKey(t.id)).toList();
  // Credits by amount, in time order, so a debit looks only at the credits of
  // its amount inside the pair window (O(n log n)). A shared reference pairs
  // at any distance, so credits are also indexed by (amount, reference).
  final byAmount = <int, List<TransferTxn>>{};
  final byReference = <(int, String), List<TransferTxn>>{};
  for (final c in free) {
    if (c.direction != Direction.credit) continue;
    byAmount.putIfAbsent(c.amount.value, () => []).add(c);
    final ref = c.reference;
    if (ref != null) {
      byReference.putIfAbsent((c.amount.value, ref), () => []).add(c);
    }
  }
  for (final list in byAmount.values) {
    list.sort((a, b) => a.at.compareTo(b.at));
  }
  final candidates = <(TransferTxn, TransferTxn)>[];
  for (final d in free) {
    if (d.direction != Direction.debit || d.merchant != null) continue;
    final near = _within(byAmount[d.amount.value], d.at);
    final ref = d.reference;
    final same = ref == null ? null : byReference[(d.amount.value, ref)];
    for (final c in {...near, ...?same}) {
      if (_linked(d, c, mine)) candidates.add((d, c));
    }
  }
  candidates.sort(_byStrength);
  for (final (d, c) in candidates) {
    if (marks.containsKey(d.id) || marks.containsKey(c.id)) continue;
    marks[d.id] = TransferMark(TransferKind.pair, linkedId: c.id);
    marks[c.id] = TransferMark(TransferKind.pair, linkedId: d.id);
  }
}

/// Marks the bank debit that paid each card-bill receipt (the card's own
/// message). Its payee can be anything (`XYZ PAYMENTS`), and as a spend it
/// would count on top of the card purchases. A receipt whose debit is already
/// known as a bill claims nothing: one bill can have two receipts, the card's
/// and the paying app's.
void _claimBills(List<TransferTxn> txns, Map<int, TransferMark> marks) {
  final debits = <int, List<TransferTxn>>{};
  for (final t in txns) {
    if (t.direction != Direction.debit || t.byCard) continue;
    debits.putIfAbsent(t.amount.value, () => []).add(t);
  }
  final receipts = [
    for (final t in txns)
      if (t.kind == TemplateKind.cardPayment && t.direction == Direction.credit)
        t,
  ]..sort((a, b) => a.at.compareTo(b.at));

  bool isBill(TransferTxn d) => marks[d.id]?.kind == TransferKind.cardBill;
  void claim(bool Function(TransferTxn debit, TransferTxn receipt) fits) {
    for (final r in receipts) {
      final near = [
        for (final d in debits[r.amount.value] ?? const <TransferTxn>[])
          if (fits(d, r)) d,
      ];
      if (near.any(isBill)) continue;
      final free = [
        for (final d in near)
          if (!marks.containsKey(d.id) &&
              d.merchant == null &&
              !sameAccount(d.account, r.account))
            d,
      ]..sort((a, b) => _byStrength((a, r), (b, r)));
      if (free.isEmpty) continue;
      marks[free.first.id] = const TransferMark(TransferKind.cardBill);
    }
  }

  claim(_sameReference);
  claim((d, r) {
    final before = r.at.difference(d.at);
    return _sameReference(d, r) ||
        (before <= cardBillWindow && before >= -cardBillAfterReceipt);
  });
}

/// The credits of [sorted] (ascending by time) within [transferPairWindow] of
/// [at], either side, found by binary search.
Iterable<TransferTxn> _within(List<TransferTxn>? sorted, DateTime at) {
  if (sorted == null) return const [];
  final from = at.subtract(transferPairWindow);
  final to = at.add(transferPairWindow);
  var low = 0;
  var high = sorted.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (sorted[mid].at.isBefore(from)) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return sorted.skip(low).takeWhile((c) => !c.at.isAfter(to));
}
