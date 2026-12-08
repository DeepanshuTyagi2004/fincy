import '../privacy/raw_text.dart';

/// One bank email as handed over by the platform layer. [body] is plain text
/// (the app converts HTML). Neither text is ever stored or logged.
final class IncomingEmail {
  IncomingEmail({
    required this.messageId,
    required this.from,
    required this.subject,
    required this.body,
    required this.receivedAt,
  }) : assert(receivedAt.isUtc, 'receivedAt must be UTC');

  /// The Gmail message id.
  final String messageId;

  /// The sender's address only, e.g. `alerts@hdfcbank.net`.
  final String from;
  final RawText subject;
  final RawText body;
  final DateTime receivedAt;
}
