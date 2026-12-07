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
/// first and last of them must start two consecutive payee words; the payee
/// may cut the last word short (`ASHA VE`), at 2 letters or more.
bool nameMatches(String userName, String payee) {
  final mine = _tokens(userName).where((t) => t.length >= 3).toList();
  if (mine.length < 2) return false;
  final first = mine.first;
  final last = mine.last;
  final theirs = _tokens(payee);
  for (var i = 0; i + 1 < theirs.length; i++) {
    final tail = theirs[i + 1];
    if (theirs[i] == first && tail.length >= 2 && last.startsWith(tail)) {
      return true;
    }
  }
  return false;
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

bool _linked(TransferTxn debit, TransferTxn credit) {
  if (debit.amount != credit.amount) return false;
  if (debit.account == null || credit.account == null) return false;
  if (sameAccount(debit.account, credit.account)) return false;
  final ref = debit.reference;
  if (ref != null && ref == credit.reference) return true;
  return debit.at.difference(credit.at).abs() <= transferPairWindow;
}

void _pair(List<TransferTxn> txns, Map<int, TransferMark> marks) {
  final free = txns.where((t) => !marks.containsKey(t.id)).toList();
  final debits = free.where(
    (t) => t.direction == Direction.debit && !t.merchant,
  );
  final credits = free.where((t) => t.direction == Direction.credit);
  final candidates =
      <(TransferTxn, TransferTxn)>[
        for (final d in debits)
          for (final c in credits)
            if (_linked(d, c)) (d, c),
      ]..sort((a, b) {
        final gap = a.$1.at
            .difference(a.$2.at)
            .abs()
            .compareTo(b.$1.at.difference(b.$2.at).abs());
        return gap != 0 ? gap : a.$1.id.compareTo(b.$1.id);
      });
  for (final (d, c) in candidates) {
    if (marks.containsKey(d.id) || marks.containsKey(c.id)) continue;
    marks[d.id] = TransferMark(TransferKind.pair, linkedId: c.id);
    marks[c.id] = TransferMark(TransferKind.pair, linkedId: d.id);
  }
}
