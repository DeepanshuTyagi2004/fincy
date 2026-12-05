import '../domain/money.dart';
import '../domain/transaction.dart';

/// An existing transaction that shares a reference with a new event.
final class TxnCandidate {
  const TxnCandidate({
    required this.id,
    required this.amount,
    required this.direction,
  });

  final int id;
  final Paise amount;
  final Direction direction;
}

sealed class ReconcileDecision {
  const ReconcileDecision();
}

final class LinkTo extends ReconcileDecision {
  const LinkTo(this.txnId);

  final int txnId;
}

final class CreateNew extends ReconcileDecision {
  const CreateNew();
}

/// Decides whether [facts] describe a transaction we already have.
// ponytail: reference-only match, no proximity match yet; add amount + time
// window matching for messages that carry no reference.
ReconcileDecision reconcile(
  TransactionFacts facts,
  List<TxnCandidate> sameReference,
) {
  if (facts.reference == null) return const CreateNew();
  for (final c in sameReference) {
    if (c.amount == facts.amount && c.direction == facts.direction) {
      return LinkTo(c.id);
    }
  }
  return const CreateNew();
}
