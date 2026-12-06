import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with [text]. The platform boundary: tests
/// override `inviteSharerProvider`.
Future<void> shareTextExternally(String text) =>
    SharePlus.instance.share(ShareParams(text: text));
