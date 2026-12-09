import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a store that throws at once leaves NotLinked, not a state error',
    () async {
      final container = ProviderContainer(
        overrides: [
          gmailStoreProvider.overrideWith((ref) => throw StateError('no keys')),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(gmailStateProvider), isA<GmailLoading>());
      await Future<void>.delayed(Duration.zero);
      expect(container.read(gmailStateProvider), isA<NotLinked>());
    },
  );
}
