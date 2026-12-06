import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'url_opener.dart';

final _vpa = RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$');

/// Whether [text] is a UPI ID (`name@bank`).
bool isValidVpa(String text) => _vpa.hasMatch(text);

/// The `upi://pay` intent of a settle-up. Fincy never moves money: the user
/// completes the payment in their UPI app. [vpa] must be valid (the payee
/// address is mandatory in the UPI link spec); the amount is in rupees with two
/// decimals. Values are percent-encoded, with `%20` for a space.
Uri upiPayUri({
  required int paise,
  required String vpa,
  required String payeeName,
  required String note,
}) {
  assert(isValidVpa(vpa), 'a UPI link needs a valid UPI ID');
  final rupees = '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
  final query = {
    'pa': vpa,
    'pn': payeeName,
    'am': rupees,
    'cu': 'INR',
    'tn': note,
  }.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
  return Uri.parse('upi://pay?$query');
}

final urlOpenerProvider = Provider<UrlOpener>((ref) => openExternally);
