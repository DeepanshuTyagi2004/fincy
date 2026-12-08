import '../privacy/raw_text.dart';

/// One payment-app notification as handed over by the platform layer.
final class IncomingNotification {
  IncomingNotification({
    required this.key,
    required this.packageName,
    required this.title,
    required this.text,
    required this.postedAt,
  }) : assert(postedAt.isUtc, 'postedAt must be UTC');

  /// The platform's notification key; stable for one notification.
  final String key;
  final String packageName;
  final RawText title;
  final RawText text;
  final DateTime postedAt;
}
