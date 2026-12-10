import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'fake_api.dart';
import 'fake_host_api.dart';
import 'shell_harness.dart';

Map<String, Object?> userJson({
  String name = 'Aarav Sharma',
  String? email,
  String orbHue = 'azure',
  String language = 'en',
  bool registryOptIn = false,
}) => {
  'id': 'u1',
  'phone': '+91 ••••• •3210',
  'name': name,
  'email': ?email,
  'orbHue': orbHue,
  'language': language,
  'registryOptIn': registryOptIn,
  'createdAt': '2026-12-01T00:00:00Z',
};

class FakeReauth implements ReauthService {
  FakeReauth({this.fail = false, this.needsPhone = false});
  final bool fail;
  final bool needsPhone;
  int calls = 0;

  @override
  Future<String> freshIdToken() async {
    calls++;
    if (needsPhone) throw const ReauthNeedsPhone();
    if (fail) throw StateError('cancelled');
    return 'fresh-token';
  }
}

class FakeAppLock implements AppLockSettings {
  FakeAppLock({this.on = false, this.fail = false});
  bool on;
  final bool fail;

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async => on;

  @override
  Future<void> setEnabled(bool enabled) async {
    if (fail) throw StateError('no biometrics');
    on = enabled;
  }
}

/// The app opened at [location] on a real engine, a [FakeApi] with a signed-in
/// session, and the user at `GET /v1/me`.
class ProfileRig {
  ProfileRig(this.api) {
    harness = ApiHarness(api, session: oldSession);
    api.on('GET', '/v1/me', (_) => FakeReply(200, user));
  }

  final FakeApi api;
  late final ApiHarness harness;
  Map<String, Object?> user = userJson();

  Future<void> pump(
    WidgetTester tester,
    FincyEngine engine, {
    String location = '/profile',
    double textScale = 1,
    Size size = const Size(390, 844),
    bool dark = true,
    bool settled = true,
    KeyStore? keys,
    ReauthService? reauth,
    FakeHostApi? host,
    bool? smsGranted = true,
    List<Override> overrides = const [],
  }) async {
    await pumpApp(
      tester,
      engine,
      initialLocation: location,
      textScale: textScale,
      size: size,
      dark: dark,
      reducedMotion: true,
      keys: keys,
      host: host,
      smsGranted: smsGranted,
      overrides: [
        apiClientProvider.overrideWithValue(harness.client),
        initialAuthStateProvider.overrideWithValue(const Ready()),
        reauthServiceProvider.overrideWithValue(reauth ?? FakeReauth()),
        settledProvider.overrideWith((ref) => Stream.value(settled)),
        ...overrides,
      ],
    );
    await settleReal(tester);
  }
}

/// Lets real asynchronous work (the engine's database) finish, then rebuilds.
Future<void> settleReal(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

/// Scrolls the first scrollable until [finder] is built and on screen.
Future<void> see(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await see(tester, finder);
  await tester.tap(finder);
  await settleReal(tester);
}
