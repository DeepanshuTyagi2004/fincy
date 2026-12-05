import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../privacy/raw_text.dart';

/// Hex HMAC-SHA256 of sender code and body. Keyed so the stored value cannot
/// be used to guess message text offline. Pass the normalised sender code
/// (`Parser.senderCode`), not the raw sender: carriers re-send the same alert
/// under a different operator prefix (AD-, VM-, BX-).
String fingerprintOf(List<int> key, String senderCode, RawText body) {
  final input = utf8.encode('$senderCode\u0000${body.reveal()}');
  return Hmac(sha256, key).convert(input).toString();
}
