import 'dart:async';

import 'package:fincy/features/splits/invite_to_fincy_sheet.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:flutter/material.dart';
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
  bool opens = true;
  bool shareFails = false;
  String? clipboard;
}

Future<_Phone> _open(
  WidgetTester tester,
  FakeApi api, {
  String phoneNumber = _phone,
  bool ios = false,
  bool canOpen = true,
  bool supportThrows = false,
  Future<void>? gate,
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final phone = _Phone()..canOpen = canOpen;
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
    dark: dark,
    textScale: textScale,
    size: size,
    overrides: [
      isIosProvider.overrideWithValue(ios),
      urlOpenerProvider.overrideWithValue((uri) async {
        phone.opened.add(uri);
        return phone.opens;
      }),
      urlSupportProvider.overrideWithValue((uri) async {
        await gate;
        if (supportThrows) throw StateError('no check');
        return phone.canOpen;
      }),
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

/// The row that sends by [channel]: sms, whatsApp, email or copy.
Finder _way(String channel) => find.byKey(ValueKey('invite-channel-$channel'));

Future<void> _send(WidgetTester tester, String channel) async {
  await tester.ensureVisible(_way(channel));
  await tester.pumpAndSettle();
  await tester.tap(_way(channel));
  await tester.pumpAndSettle();
}

/// Which of WhatsApp and SMS is listed first.
bool _whatsAppLeads(WidgetTester tester) =>
    tester.getTopLeft(_way('whatsApp')).dy < tester.getTopLeft(_way('sms')).dy;

Future<void> _more(WidgetTester tester) async {
  await tester.ensureVisible(find.text('More ways'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('More ways'));
  await tester.pumpAndSettle();
}

String _field(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('invite-message')))
    .controller!
    .text;

void main() {
  group('invite to Fincy', () {
    for (final dark in [true, false]) {
      shellTest('fits 320x568 at 2.0 text scale (dark: $dark)', (tester) async {
        await _open(
          tester,
          _api(),
          dark: dark,
          textScale: 2,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        for (final way in ['whatsApp', 'sms', 'email', 'copy']) {
          expect(_way(way), findsOneWidget);
        }
      });
    }

    shellTest('shows who is invited and the message in an editable field', (
      tester,
    ) async {
      await _open(tester, _api());
      expect(find.text('Invite to Fincy'), findsOneWidget);
      expect(find.text('Invite Kabir'), findsOneWidget);
      expect(find.text('Not on Fincy yet · $_phone'), findsOneWidget);
      expect(_field(tester), _message);
    });

    shellTest('no referral code: the link has no ref', (tester) async {
      await _open(tester, _api(referral: false));
      expect(
        _field(tester),
        'Hi Kabir! Aarav uses Fincy to split bills and track spending. '
        'Join me on Fincy: https://deepanshutyagi2004.github.io/fincy/',
      );
    });

    shellTest('WhatsApp leads when it can open, and sends at a tap', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      expect(_whatsAppLeads(tester), isTrue);
      await _send(tester, 'whatsApp');
      final uri = phone.opened.single;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/919811111111');
      expect(uri.queryParameters['text'], _message);
      expect(phone.shared, isEmpty);
    });

    shellTest('SMS leads when WhatsApp cannot open', (tester) async {
      final phone = await _open(tester, _api(), canOpen: false);
      expect(_whatsAppLeads(tester), isFalse);
      await _send(tester, 'sms');
      final uri = phone.opened.single;
      expect(uri.scheme, 'sms');
      expect(uri.path, _phone);
      expect(uri.queryParameters['body'], _message);
      expect(uri.toString(), startsWith('sms:$_phone?body=Hi%20Kabir'));
    });

    shellTest('Email opens mailto with the message as the body', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      await _send(tester, 'email');
      final uri = phone.opened.single;
      expect(uri.scheme, 'mailto');
      expect(uri.queryParameters['body'], _message);
    });

    shellTest('an edited message is what goes out', (tester) async {
      final phone = await _open(tester, _api());
      await tester.enterText(
        find.byKey(const ValueKey('invite-message')),
        'Join us',
      );
      await _send(tester, 'sms');
      expect(phone.opened.single.queryParameters['body'], 'Join us');
      await _more(tester);
      expect(phone.shared, ['Join us']);
    });

    shellTest('WhatsApp falls back to share when it stops opening', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      phone.canOpen = false;
      await _send(tester, 'whatsApp');
      expect(phone.opened, isEmpty);
      expect(phone.shared, [_message]);
    });

    shellTest('a mail app that will not open falls back to share', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      phone.opens = false;
      await _send(tester, 'email');
      expect(phone.shared, [_message]);
    });

    shellTest('a failing availability check leaves SMS first', (tester) async {
      await _open(tester, _api(), supportThrows: true);
      expect(_whatsAppLeads(tester), isFalse);
    });

    shellTest('a way can be used before the check ends', (tester) async {
      final gate = Completer<void>();
      final phone = await _open(tester, _api(), gate: gate.future);
      await _send(tester, 'email');
      expect(phone.opened.single.scheme, 'mailto');
      gate.complete();
      await tester.pumpAndSettle();
      expect(_whatsAppLeads(tester), isTrue);
    });

    shellTest('More ways opens the share sheet with the message', (
      tester,
    ) async {
      final phone = await _open(tester, _api());
      await _more(tester);
      expect(phone.shared, [_message]);
      expect(phone.opened, isEmpty);
    });

    shellTest('a share sheet that will not open says so', (tester) async {
      final phone = await _open(tester, _api());
      phone.shareFails = true;
      await _more(tester);
      expect(phone.shared, isEmpty);
      expect(find.text("Could not open that app."), findsOneWidget);
    });

    shellTest('Copy puts the message on the clipboard', (tester) async {
      final phone = await _open(tester, _api());
      await _send(tester, 'copy');
      expect(phone.clipboard, _message);
      expect(find.text('Message copied'), findsOneWidget);
    });

    shellTest('legacy phone formats still give a normalised sms and wa.me', (
      tester,
    ) async {
      final phone = await _open(tester, _api(), phoneNumber: '98111 11111');
      await _send(tester, 'whatsApp');
      expect(phone.opened.last.path, '/919811111111');
      await _send(tester, 'sms');
      expect(phone.opened.last.path, _phone);
    });

    shellTest('a 0-prefixed legacy number is normalised too', (tester) async {
      final phone = await _open(tester, _api(), phoneNumber: '09811111111');
      await _send(tester, 'sms');
      expect(phone.opened.single.path, _phone);
    });

    shellTest('iOS puts the sms body after an ampersand', (tester) async {
      final phone = await _open(tester, _api(), ios: true);
      await _send(tester, 'sms');
      expect(
        phone.opened.single.toString(),
        startsWith('sms:$_phone&body=Hi%20Kabir'),
      );
    });
  });
}
