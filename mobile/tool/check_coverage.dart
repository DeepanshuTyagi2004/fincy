import 'dart:io';

/// Hand-written files left out of the gate, each with its reason.
const _excluded = {
  'lib/main.dart':
      'main() calls the path_provider and flutter_secure_storage plugins and '
      'runApp, which need a device; startApp holds the tested logic',
  'lib/app/key_store.dart':
      'SecureKeyStore wraps the flutter_secure_storage plugin, which needs a '
      'device; KeyStore is faked at the platform boundary in tests',
  'lib/app/firebase_push_messaging.dart':
      'only the raw firebase_core and firebase_messaging calls, which need a '
      'device and the owner\'s config; PushMessaging is faked at the platform '
      'boundary in tests and the data mapping lives in PushMessage.fromRaw',
  'lib/app/platform_services.dart':
      'only the raw Firebase, Truecaller, Google, Apple, sms_autofill and '
      'permission_handler calls, which need a device and the owner\'s '
      'config; error mapping and unlock decisions live in covered files '
      '(sign_in_errors.dart, device_authenticator.dart)',
  'lib/app/theme/fincy_motion.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/features/splits/url_opener.dart':
      'one call into the url_launcher plugin, which needs a device; the opener '
      'is faked at the platform boundary in tests',
  'lib/features/splits/share_text.dart':
      'one call into the share_plus plugin, which needs a device; the sharer '
      'is faked at the platform boundary in tests',
  'lib/features/splits/system_contact.dart':
      'one call into the flutter_native_contact_picker plugin, which needs a '
      'device; the picker is faked at the platform boundary in tests',
  'lib/features/splits/system_photo.dart':
      'the image_picker camera and gallery call, which needs a device; the '
      'picker is faked at the platform boundary in tests',
  'lib/features/profile/share_csv.dart':
      'one call into the share_plus plugin, which needs a device; the CSV '
      'sharer is faked at the platform boundary in tests',
  'lib/features/statement/pdfrx_statement_pdf.dart':
      'the pdfrx PDF engine, which needs a device; StatementPdf is faked at '
      'the platform boundary in tests',
  'lib/features/statement/statement_file_picker.dart':
      'one call into the file_selector plugin, which needs a device; the '
      'picker is faked at the platform boundary in tests',
  // Only `static const` fields (abstract final classes): nothing to execute.
  'lib/app/theme/splits_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/sorting_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/profile_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/ripple_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/habits_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/first_run_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/home_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/premium_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/brand_colors.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/scan_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/popup_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/insights_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/calendar_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/txn_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/save_more_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/read_glow_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/refresh_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/swipe_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/lock_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/bank_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/frame_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/orb_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/control_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/silk_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
  'lib/app/theme/number_tokens.dart':
      'compile-time constants only, no executable lines (absent from lcov)',
};

/// Generated output left out of the gate, by path prefix, each with its reason.
const _excludedPrefixes = {
  'lib/l10n/gen/': 'flutter gen-l10n output, not hand-written',
};

/// Fails (exit 1) unless every line of hand-written code under `lib/` is
/// covered in `coverage/lcov.info`.
void main() {
  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln('coverage/lcov.info missing; run flutter test --coverage');
    exit(1);
  }

  final packageRoot = Directory.current.absolute.path;
  var covered = 0;
  var total = 0;
  var inScope = false;
  var file = '';
  final seen = <String>{};

  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      file = _relativeToPackage(line.substring(3), packageRoot);
      seen.add(file);
      inScope =
          file.startsWith('lib/') &&
          !_isGenerated(file) &&
          !_excluded.containsKey(file);
    } else if (inScope && line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      total++;
      if (int.parse(parts[1]) == 0) {
        stdout.writeln('$file:${parts[0]}');
      } else {
        covered++;
      }
    }
  }

  // A file no test imports is absent from lcov, and would pass unnoticed.
  var missing = 0;
  for (final entity in Directory('lib').listSync(recursive: true)) {
    final path = entity.path.replaceAll('\\', '/');
    if (entity is! File || !path.endsWith('.dart')) continue;
    if (_isGenerated(path) || _excluded.containsKey(path)) continue;
    if (!seen.contains(path)) {
      stdout.writeln('not in lcov: $path');
      missing++;
    }
  }

  _excluded.forEach((file, why) => stdout.writeln('excluded $file: $why'));
  _excludedPrefixes.forEach(
    (prefix, why) => stdout.writeln('excluded $prefix*: $why'),
  );
  stdout.writeln(
    'excluded *.g.dart: generated (build_runner, Pigeon contract.g.dart), '
    'not hand-written',
  );

  final percent = total == 0 ? 0.0 : covered * 100 / total;
  stdout.writeln('$covered/$total ${percent.toStringAsFixed(1)}%');
  if (total == 0 || covered != total || missing > 0) exit(1);
}

String _relativeToPackage(String path, String packageRoot) {
  final normalized = path.replaceAll('\\', '/');
  final root = '${packageRoot.replaceAll('\\', '/')}/';
  return normalized.startsWith(root)
      ? normalized.substring(root.length)
      : normalized;
}

bool _isGenerated(String file) =>
    file.endsWith('.g.dart') ||
    _excludedPrefixes.keys.any((prefix) => file.startsWith(prefix));
