import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'url_opener.dart';

/// Opens a link outside Fincy (the privacy policy, a support mail). Tests
/// override it: nothing real opens in a test.
final urlOpenerProvider = Provider<UrlOpener>((ref) => openExternally);
