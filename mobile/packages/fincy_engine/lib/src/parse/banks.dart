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
    this.emailSenders = const [],
    this.emailVerified = false,
  });

  final String id;
  final String name;
  final BankKind kind;

  /// Upper-case sender codes.
  final List<String> senders;
  final bool verified;

  /// Lower-case sender addresses (`alerts@hdfcbank.net`) or whole domains
  /// (`@alerts.sbi.co.in`) the bank's alert emails come from.
  final List<String> emailSenders;

  /// True when [emailSenders] were seen on a real inbox.
  final bool emailVerified;
}

/// A payment or bank app whose notifications Fincy may read. [app] is its
/// short id, [bank] the bank id when it is a bank's own app.
final class NotificationApp {
  const NotificationApp({
    required this.package,
    required this.app,
    required this.name,
    this.bank,
  });

  final String package;
  final String app;

  /// What the app is called; the `bank` of a payment it reports when no bank
  /// is named.
  final String name;
  final String? bank;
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
