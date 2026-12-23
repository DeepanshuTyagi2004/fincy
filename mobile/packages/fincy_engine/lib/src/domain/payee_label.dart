import 'transaction.dart';

/// Which words a row uses for its payee when the bank named none (#102).
enum PayeeLabelKind {
  /// The counterparty or UPI id; [PayeeLabel.name] is it.
  payee,

  /// Credit that is the other leg of an own-account pair: "From your HDFC
  /// account ••6033". [PayeeLabel.name] is the sending bank, [PayeeLabel.last4]
  /// its account.
  transferFrom,

  /// Debit that is the other leg of an own-account pair.
  transferTo,

  /// A card bill with no payee; [PayeeLabel.name] is the issuer.
  cardBill,

  /// Nothing else is known: [PayeeLabel.method] and the bank in
  /// [PayeeLabel.name].
  method,

  /// A typed-in entry with no label.
  manual,

  /// The cash part of a split share whose payment named no payee.
  cashPart,
}

/// A structured label. The app turns it into words with its own strings, so
/// the engine holds no copy.
final class PayeeLabel {
  const PayeeLabel(this.kind, {this.name, this.last4, this.method});

  final PayeeLabelKind kind;
  final String? name;
  final String? last4;
  final PaymentMethod? method;
}

/// The bank and account on the other leg of a self-transfer pair.
final class TransferPeer {
  const TransferPeer({required this.bank, this.last4});

  final String bank;
  final String? last4;
}
