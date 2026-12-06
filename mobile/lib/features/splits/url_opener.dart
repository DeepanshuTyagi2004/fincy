import 'package:url_launcher/url_launcher.dart';

/// Opens a URL in another app; false when none handles it. The platform
/// boundary: tests override [urlOpenerProvider].
typedef UrlOpener = Future<bool> Function(Uri uri);

/// The real [UrlOpener]: hands the URL to the app that handles it.
Future<bool> openExternally(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);
