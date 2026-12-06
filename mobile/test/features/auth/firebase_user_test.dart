import 'package:fincy/features/auth/firebase_user.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('providerOf', () {
    test('maps the Firebase provider ids', () {
      expect(providerOf(['google.com']), SignInProvider.google);
      expect(providerOf(['apple.com']), SignInProvider.apple);
      expect(providerOf(['phone']), SignInProvider.phone);
    });

    test('a linked account gets Google, then Apple, then phone', () {
      expect(providerOf(['phone', 'google.com']), SignInProvider.google);
      expect(providerOf(['phone', 'apple.com']), SignInProvider.apple);
      expect(
        providerOf(['apple.com', 'google.com', 'phone']),
        SignInProvider.google,
      );
    });

    test('unknown or no providers are null', () {
      expect(providerOf(['password']), isNull);
      expect(providerOf(const []), isNull);
    });
  });

  group('recentToken', () {
    final now = DateTime.utc(2026, 12, 6, 12);
    var fetched = 0;
    FirebaseUserFacts user(DateTime? at) => FirebaseUserFacts(
      providerIds: const ['phone'],
      lastSignInTime: at,
      freshToken: () async {
        fetched++;
        return 'fresh';
      },
    );

    setUp(() => fetched = 0);

    test('no user, no token', () async {
      expect(await recentToken(null, now), isNull);
    });

    test('no sign-in time, no token', () async {
      expect(await recentToken(user(null), now), isNull);
      expect(fetched, 0);
    });

    test('inside the window gives a refreshed token', () async {
      final at = now.subtract(const Duration(minutes: 3, seconds: 59));
      expect(await recentToken(user(at), now), 'fresh');
      expect(fetched, 1);
    });

    test('4 minutes or older gives none and does not fetch', () async {
      final at = now.subtract(const Duration(minutes: 4));
      expect(await recentToken(user(at), now), isNull);
      expect(fetched, 0);
    });

    test('a sign-in time in the future is not recent', () async {
      expect(
        await recentToken(user(now.add(const Duration(hours: 1))), now),
        isNull,
      );
    });
  });
}
