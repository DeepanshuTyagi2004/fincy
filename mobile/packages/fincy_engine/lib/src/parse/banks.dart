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
    this.strict = false,
  });

  final String id;
  final String name;
  final BankKind kind;

  /// Upper-case sender codes.
  final List<String> senders;
  final bool verified;

  /// Lower-case sender addresses (`alerts@hdfcbank.net`) or whole domains
  /// (`@alerts.sbi.co.in`) the bank's alert emails come from. A `.bank.in`
  /// domain covers its subdomains too.
  final List<String> emailSenders;

  /// True when [emailSenders] were seen on a real inbox.
  final bool emailVerified;

  /// Its emails count by themselves only when plain (see `strict.dart`).
  final bool strict;

  /// The words this bank calls itself in its messages, lower-case: its id, the
  /// words of its name, the initials of the name ("jkb", "ubi"), its sender
  /// codes with and without the "bank" in them ("hdfcbk", "kbl" of KBLBNK),
  /// and the id or a code spelt out with "bank" ("citibank", "mahabank").
  Set<String> get words {
    final named = name
        .toLowerCase()
        .split(RegExp('[^a-z]+'))
        .where((w) => w.length > 1)
        .toList();
    final stems = [
      for (final code in senders)
        code.toLowerCase().replaceFirst(RegExp(r'(?:ba?nk|bk|b)$'), ''),
    ];
    return {
      id,
      '${id}bank',
      for (final code in senders) code.toLowerCase(),
      for (final stem in stems) '${stem}bank',
      // Canara writes its IFSC letters.
      if (id == 'canara') 'cnrb',
      ...named,
      named.map((w) => w[0]).join(),
      named.where((w) => w != 'of').map((w) => w[0]).join(),
      ...stems,
    }..removeWhere((w) => w.length < 2);
  }
}

/// A payment or bank app whose notifications Fincy may read. [app] is its
/// short id, [bank] the bank id when it is a bank's own app.
final class NotificationApp {
  const NotificationApp({
    required this.package,
    required this.app,
    required this.name,
    this.bank,
    this.strict = false,
  });

  final String package;
  final String app;

  /// What the app is called; the `bank` of a payment it reports when no bank
  /// is named.
  final String name;
  final String? bank;

  /// Its notifications count by themselves only when plain (see
  /// `strict.dart`).
  final bool strict;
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
