import 'package:fincy/app/app.dart';
import 'package:fincy/app/auth/auth_redirect.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/router.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/auth/sign_in_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/lock/lock_page.dart';
import 'package:fincy/features/onboarding/swipes_page.dart';
import 'package:fincy/features/shell/placeholder_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester,
  AuthState initial,
  String at,
) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final engine = await openEngine(tester);
  final container = ProviderContainer(
    overrides: [
      initialAuthStateProvider.overrideWithValue(initial),
      engineProvider.overrideWithValue(engine),
      ambientMotionProvider.overrideWithValue(false),
      smsPermissionGrantedProvider.overrideWithValue(true),
      authenticatorProvider.overrideWithValue(_Denies()),
    ],
  );
  addTearDown(container.dispose);
  final auth = AuthRouting(container);
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: FincyApp(
        router: createRouter(initialLocation: at, auth: auth),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

String _shown(WidgetTester tester) =>
    tester.widget<PlaceholderPage>(find.byType(PlaceholderPage)).path;

void main() {
  shellTest('signed out opens on sign-in', (tester) async {
    await _pump(tester, const SignedOut(), Routes.home);
    expect(find.byType(SignInPage), findsOneWidget);
  });

  shellTest('ready opens Home; signing out moves to sign-in', (tester) async {
    final c = await _pump(tester, const Ready(), Routes.signIn);
    expect(find.byType(HomePage), findsOneWidget);
    c.read(authStateProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(find.byType(SignInPage), findsOneWidget);
    c.read(authStateProvider.notifier).startOnboarding(OnboardingStep.swipes);
    await tester.pumpAndSettle();
    expect(find.byType(SwipesPage), findsOneWidget);
    c.read(authStateProvider.notifier).lock();
    await tester.pumpAndSettle();
    expect(find.byType(LockPage), findsOneWidget);
  });

  shellTest('every placeholder route resolves while ready', (tester) async {
    final c = await _pump(tester, const Ready(), Routes.placeholders.first);
    expect(c.read(authStateProvider), isA<Ready>());
    for (final path in Routes.placeholders) {
      final router = GoRouter.of(tester.element(find.byType(PlaceholderPage)));
      router.go(path.replaceAll(':id', '7').replaceAll(':section', 'x'));
      await tester.pumpAndSettle();
      expect(_shown(tester), path, reason: path);
    }
  });

  shellTest('without auth routing every route is open', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        child: FincyApp(router: createRouter(initialLocation: Routes.signIn)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SignInPage), findsOneWidget);
  });
}

class _Denies implements Authenticator {
  @override
  Future<UnlockResult> authenticate(String reason) async => UnlockResult.failed;
}
