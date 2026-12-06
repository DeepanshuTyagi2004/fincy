import 'key_store.dart';

const _onboardedKeyName = 'onboarding_done';
const _onboardedValue = [1];

/// Whether the first-run flow has been completed. Kept in secure storage next
/// to, but apart from, the database key: a wiped store shows onboarding again,
/// which matches the fresh database that follows.
Future<bool> readOnboarded(KeyStore keys) async =>
    (await keys.read(_onboardedKeyName)) != null;

Future<void> markOnboarded(KeyStore keys) =>
    keys.write(_onboardedKeyName, _onboardedValue);
