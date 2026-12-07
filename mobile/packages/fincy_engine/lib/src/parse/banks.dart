import '../domain/transaction.dart';

/// What kind of institution a [BankInfo] is.
enum BankKind { bank, smallFinanceBank, paymentsBank, wallet, card }

/// One institution and the SMS sender codes it uses (`HDFCBK`, never
/// `AD-HDFCBK`). [verified] is true when the codes were seen on a real phone.
final class BankInfo {
  const BankInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.senders,
    required this.verified,
  });

  final String id;
  final String name;
  final BankKind kind;

  /// Upper-case sender codes.
  final List<String> senders;
  final bool verified;
}

/// The sender code as [bySender] knows it: [rawCode] if listed, else
/// [rawCode] without its last character (a hyphenless `HDFCBK-S` arrives as
/// `HDFCBKS`) if that is listed, else null.
String? resolveBankCode(String rawCode, Map<String, BankInfo> bySender) {
  if (bySender.containsKey(rawCode)) return rawCode;
  if (rawCode.length < 2) return null;
  final trimmed = rawCode.substring(0, rawCode.length - 1);
  return bySender.containsKey(trimmed) ? trimmed : null;
}
