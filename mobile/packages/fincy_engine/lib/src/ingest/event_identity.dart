import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../privacy/raw_text.dart';

/// Hex HMAC-SHA256 of sender and body. Keyed so the stored value cannot be
/// used to guess message text offline. The sender is part of the input, so
/// the same text from a different sender prefix is a different event.
String fingerprintOf(List<int> key, String sender, RawText body) {
  final input = utf8.encode('$sender\u0000${body.reveal()}');
  return Hmac(sha256, key).convert(input).toString();
}
