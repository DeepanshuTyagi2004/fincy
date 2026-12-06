import '../privacy/raw_text.dart';
import 'bundle.dart';

/// The gate's patterns as plain strings, for the platform side to mirror.
/// Every pattern is matched case-insensitively and with dot-matches-all
/// (Kotlin must use `CASE_INSENSITIVE` and `DOTALL`).
typedef GatePolicyWire = ({
  String senderPattern,
  String currencyPattern,
  List<String> credentialPatterns,
});

/// Cheap pre-filter: a message is admitted only if it comes from a bank
/// sender, mentions a rupee amount and is not a credential (OTP) message.
final class GatePolicy {
  GatePolicy._(this._sender, this._currency, this._credentials);

  factory GatePolicy.fromBundle(ParserBundle bundle) => GatePolicy._(
    bundle.bankSender,
    bundle.currency,
    List.unmodifiable(bundle.otp),
  );

  final RegExp _sender;
  final RegExp _currency;
  final List<RegExp> _credentials;

  bool admits(String sender, RawText body) {
    if (!_sender.hasMatch(sender)) return false;
    final text = body.reveal();
    if (!_currency.hasMatch(text)) return false;
    return !_credentials.any((p) => p.hasMatch(text));
  }

  GatePolicyWire toWire() => (
    senderPattern: _sender.pattern,
    currencyPattern: _currency.pattern,
    credentialPatterns: [for (final p in _credentials) p.pattern],
  );
}
