import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'url_opener.dart';

/// The `upi://pay` intent of a settle-up. Fincy never moves money: the user
/// completes the payment in their UPI app. [vpa] is the friend's UPI ID, when
/// the user knows it; amounts are in rupees with two decimals.
Uri upiPayUri({
  required int paise,
  required String payeeName,
  required String note,
  String? vpa,
}) {
  final rupees = '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
  return Uri(
    scheme: 'upi',
    host: 'pay',
    queryParameters: {
      if (vpa != null && vpa.isNotEmpty) 'pa': vpa,
      'pn': payeeName,
      'am': rupees,
      'cu': 'INR',
      'tn': note,
    },
  );
}

final urlOpenerProvider = Provider<UrlOpener>((ref) => openExternally);
