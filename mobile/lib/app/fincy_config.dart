import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Values set per build with `--dart-define`.
abstract final class FincyConfig {
  /// `--dart-define=FINCY_APP_VERSION=1.0.0`. Empty when the build does not
  /// set it; About then shows no version row (package_info_plus is not a
  /// dependency).
  static const appVersion = String.fromEnvironment('FINCY_APP_VERSION');

  /// `--dart-define=FINCY_PRIVACY_URL=...`. The default is the draft policy
  /// published from `site/` on GitHub Pages.
  static const privacyUrl = String.fromEnvironment(
    'FINCY_PRIVACY_URL',
    defaultValue: 'https://deepanshutyagi2004.github.io/fincy/privacy.html',
  );
}

/// The version About shows; empty hides the row. Tests override it.
final appVersionProvider = Provider<String>((_) => FincyConfig.appVersion);
