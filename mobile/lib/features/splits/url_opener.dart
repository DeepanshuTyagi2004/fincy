import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a URL in another app; false when none handles it. The platform
/// boundary: tests override [urlOpenerProvider].
typedef UrlOpener = Future<bool> Function(Uri uri);

/// The real [UrlOpener]: hands the URL to the app that handles it.
Future<bool> openExternally(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// Opens a link outside Fincy (the privacy policy, a support mail). Tests
/// override it: nothing real opens in a test.
final urlOpenerProvider = Provider<UrlOpener>((ref) => openExternally);

/// Whether some app can open a URL. The platform boundary for the check that
/// comes before [UrlOpener]: tests override [urlSupportProvider].
typedef UrlSupport = Future<bool> Function(Uri uri);

/// The real [UrlSupport].
Future<bool> canOpenExternally(Uri uri) => canLaunchUrl(uri);

final urlSupportProvider = Provider<UrlSupport>((ref) => canOpenExternally);

/// Whether this is an iPhone: its `sms:` links take the body after `&`, not
/// `?`. Tests override it.
final isIosProvider = Provider<bool>(
  (ref) => defaultTargetPlatform == TargetPlatform.iOS,
);
