// TEMP: replaced by agent A's implementation on merge.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/scan_to_pay.dart';

/// Opens [uri] in a UPI app; false when none could take it.
Future<bool> openUpiPayment(BuildContext context, WidgetRef ref, String uri) =>
    ref.read(upiHandoffProvider).open(uri);
