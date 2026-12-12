import 'package:fincy/features/splits/invite_to_fincy_sheet.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _phone = '+919811111111';
const _link = 'https://deepanshutyagi2004.github.io/fincy/?ref=K7M2QX9P';
const _message =
    'Hi Kabir! Aarav uses Fincy to split bills and track spending. '
    'Join me on Fincy: $_link';

FakeApi _api({bool referral = true}) {
  final api = splitsApi()
    ..on(
      'GET',
      '/v1/me',
      (_) => const FakeReply(200, {'id': meId, 'name': 'Aarav'}),
    );
  if (referral) {
    api.on(
      'GET',
      '/v1/referrals/me',
      (_) => const FakeReply(200, {
        'code': 'K7M2QX9P',
        'joined': 0,
        'freeMonthsEarned': 0,
      }),
    );
  }
  return api;
}

/// What the fake phone saw.
class _Phone {
  final opened = <Uri>[];
  final shared = <String>[];
  bool canOpen = true;
  bool shareFails = false;
  String? clipboard;
}

Future<_Phone> _open(
  WidgetTester tester,
  FakeApi api, {
  String phoneNumber = _phone,
  bool ios = false,
}) async {
  final phone = _Phone();
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        phone.clipboard = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  await openSplits(
    tester,
    api,
    overrides: [
      isIosProvider.overrideWithValue(ios),
      urlOpenerProvider.overrideWithValue((uri) async {
        phone.opened.add(uri);
        return true;
      }),
      urlSupportProvider.overrideWithValue((uri) async => phone.canOpen),
      inviteSharerProvider.overrideWithValue((t) async {
        if (phone.shareFails) throw StateError('no share sheet');
        phone.shared.add(t);
      }),
    ],
  );
  showInviteToFincy(
    tester.element(find.byType(SplitsPage)),
    name: 'Kabir',
    phone: phoneNumber,
  );
  await tester.pumpAndSettle();
  return phone;
}

void main() {
  group('invite to Fincy', () {
    shellTest('shows the message with the referral link', (tester) async {
      await _open(tester, _api());
      expect(find.text('Invite to Fincy'), findsOneWidget);
      expect(find.text(_message), findsOneWidget);
    });

    shellTest('no referral code: the link has no ref', (tester) async {
      await _open(tester, _api(referral: false));
      expect(
        find.text(
          'Hi Kabir! Aarav uses Fincy to split bills and track spending. '
          'Join me on Fincy: https://deepanshutyagi2004.github.io/fincy/',
        ),
        findsOneWidget,
      );
    });

    shellTest('SMS row launches sms: with encoded body', (tester) async {
      final phone = await _open(tester, _api());
      await tester.tap(find.text('SMS'));
      await tester.pumpAndSettle();
      final uri = phone.opened.single;
      expect(uri.scheme, 'sms');
      expect(uri.path, _phone);
      expect(uri.queryParameters['body'], _message);
      expect(uri.toString(), startsWith('sms:$_phone?body=Hi%20Kabir'));
    });

    shellTest('WhatsApp launches wa.me with the digits and encoded text', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      final uri = phone.opened.single;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/919811111111');
      expect(uri.queryParameters['text'], _message);
      expect(phone.shared, isEmpty);
    });

    shellTest('WhatsApp falls back to share when not installed', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      phone.canOpen = false;
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(phone.opened, isEmpty);
      expect(phone.shared, [_message]);
    });

    shellTest('More apps opens the share sheet with the message', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      await tester.tap(find.text('More apps'));
      await tester.pumpAndSettle();
      expect(phone.shared, [_message]);
      expect(phone.opened, isEmpty);
    });

    shellTest('a share sheet that will not open says so', (tester) async {
      final phone = await _open(tester, _api());
      phone.shareFails = true;
      await tester.tap(find.text('More apps'));
      await tester.pumpAndSettle();
      expect(phone.shared, isEmpty);
      expect(find.text("Could not open that app."), findsOneWidget);
    });

    shellTest('copy puts message on clipboard', (tester) async {
      final phone = await _open(tester, _api());
      await tester.tap(find.text('Copy message'));
      await tester.pumpAndSettle();
      expect(phone.clipboard, _message);
      expect(find.text('Message copied'), findsOneWidget);
    });

    shellTest('legacy phone formats still give a normalised sms and wa.me', (
      tester,
    ) async {
      final phone = await _open(tester, _api(), phoneNumber: '98111 11111');
      await tester.tap(find.text('SMS'));
      await tester.pumpAndSettle();
      expect(phone.opened.last.path, _phone);
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(phone.opened.last.path, '/919811111111');
    });

    shellTest('a 0-prefixed legacy number is normalised too', (tester) async {
      final phone = await _open(tester, _api(), phoneNumber: '09811111111');
      await tester.tap(find.text('SMS'));
      await tester.pumpAndSettle();
      expect(phone.opened.single.path, _phone);
    });

    shellTest('iOS puts the sms body after an ampersand', (tester) async {
      final phone = await _open(tester, _api(), ios: true);
      await tester.tap(find.text('SMS'));
      await tester.pumpAndSettle();
      expect(
        phone.opened.single.toString(),
        startsWith('sms:$_phone&body=Hi%20Kabir'),
      );
    });
  });
}
