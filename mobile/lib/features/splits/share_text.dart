import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with [text]. The platform boundary: tests
/// override `inviteSharerProvider`.
Future<void> shareTextExternally(String text) =>
    SharePlus.instance.share(ShareParams(text: text));

/// The page a friend opens to get Fincy; with a referral code it carries it.
String fincyInviteLink(String? referralCode) {
  const base = 'https://deepanshutyagi2004.github.io/fincy/';
  return referralCode == null || referralCode.isEmpty
      ? base
      : '$base?ref=$referralCode';
}
