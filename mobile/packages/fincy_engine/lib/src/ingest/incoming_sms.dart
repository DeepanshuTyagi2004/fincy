import '../privacy/raw_text.dart';

/// One SMS as handed over by the platform layer.
final class IncomingSms {
  IncomingSms({
    required this.sender,
    required this.body,
    required this.receivedAt,
    this.inboxId,
  }) : assert(receivedAt.isUtc, 'receivedAt must be UTC');

  final String sender;
  final RawText body;
  final DateTime receivedAt;
  final int? inboxId;
}
