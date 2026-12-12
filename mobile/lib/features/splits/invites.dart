import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'share_text.dart';

/// Hands text to the system share sheet; tests override it.
typedef InviteSharer = Future<void> Function(String text);

final inviteSharerProvider = Provider<InviteSharer>(
  (ref) => shareTextExternally,
);
