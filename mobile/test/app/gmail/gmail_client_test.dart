// The tests read RawText back to check the parsing.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fincy/app/gmail/gmail_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/gmail_fakes.dart';

void main() {
  group('message parsing', () {
    ({String id, String from, String body, DateTime at})? parse(
      Map<String, Object?> json,
    ) {
      final e = parseGmailMessage(json);
      return e == null
          ? null
          : (
              id: e.messageId,
              from: e.from,
              body: e.body.reveal(),
              at: e.receivedAt,
            );
    }

    test('multipart picks text/plain', () {
      final e = parse(
        gmailMessage('m1', plain: 'plain text', html: '<p>html text</p>'),
      )!;
      expect(e.body, 'plain text');
      expect(e.from, 'alerts@hdfcbank.net');
      expect(e.id, 'm1');
      expect(e.at, DateTime.utc(2026, 12, 8, 4, 30));
      expect(e.at.isUtc, isTrue);
    });

    test('html-only body converted to text', () {
      final e = parse(
        gmailMessage(
          'm2',
          html:
              '<style>p{color:red}</style><script>x()</script><p>Rs.&nbsp;499 '
              '&amp; &#8377;5 &#x20B9;6</p><br>Done&bogus;',
        ),
      )!;
      expect(e.body, 'Rs. 499 & ₹5 ₹6 Done&bogus;');
    });

    test('an empty text/plain falls back to html', () {
      final e = parse(gmailMessage('m3', plain: '  ', html: '<b>hi</b>'))!;
      expect(e.body, 'hi');
    });

    test('nested parts are walked and attachments skipped', () {
      final json = gmailMessage(
        'm4',
        payload: {
          'mimeType': 'multipart/mixed',
          'headers': [
            {'name': 'FROM', 'value': 'alerts@hdfcbank.net'},
          ],
          'parts': [
            {
              'mimeType': 'text/plain',
              'filename': 'a.txt',
              'body': {'data': b64('attachment')},
            },
            {
              'mimeType': 'multipart/alternative',
              'parts': [
                {
                  'mimeType': 'text/plain',
                  'body': {'data': b64('nested body')},
                },
              ],
            },
          ],
        },
      );
      final e = parse(json)!;
      expect(e.body, 'nested body');
      expect(e.from, 'alerts@hdfcbank.net');
    });

    test('every text/plain part is joined', () {
      Map<String, Object?> part(String text) => {
        'mimeType': 'text/plain',
        'body': {'data': b64(text)},
      };
      final json = gmailMessage(
        'm6',
        payload: {
          'mimeType': 'multipart/mixed',
          'headers': [
            {'name': 'From', 'value': 'a@b.co'},
          ],
          'parts': [part('first'), part('second')],
        },
      );
      expect(parse(json)!.body, 'first\nsecond');
    });

    test('the part charset is honoured', () {
      String bodyIn(String? charset, List<int> bytes) {
        final json = gmailMessage(
          'm7',
          payload: {
            'mimeType': 'text/plain',
            'headers': [
              {'name': 'From', 'value': 'a@b.co'},
              if (charset != null)
                {
                  'name': 'Content-Type',
                  'value': 'text/plain; charset="$charset"',
                },
            ],
            'body': {'data': base64Url.encode(bytes)},
          },
        );
        return parse(json)!.body;
      }

      final latin = [0x52, 0x73, 0x20, 0xE9]; // "Rs é" in ISO-8859-1
      expect(bodyIn('iso-8859-1', latin), 'Rs é');
      expect(bodyIn('ISO-8859-1', latin), 'Rs é');
      expect(bodyIn('windows-1252', latin), 'Rs é');
      expect(bodyIn('utf-8', utf8.encode('Rs ₹')), 'Rs ₹');
      expect(bodyIn('x-unknown', utf8.encode('Rs ₹')), 'Rs ₹');
      expect(bodyIn(null, utf8.encode('Rs ₹')), 'Rs ₹');
    });

    test('a single-part message and a padded body decode', () {
      final data = base64Url.encode(utf8.encode('one part ₹'));
      final json = gmailMessage(
        'm5',
        payload: {
          'mimeType': 'text/plain',
          'headers': [
            {'name': 'From', 'value': 'a@b.co'},
          ],
          'body': {'data': data},
        },
      );
      expect(parse(json)!.body, 'one part ₹');
    });

    test('messages without a sender, body, date or id are dropped', () {
      expect(parse(gmailMessage('x', plain: 'a', from: '')), isNull);
      expect(parse(gmailMessage('x')), isNull);
      expect(parse({'id': 'x', 'internalDate': 'soon', 'payload': {}}), isNull);
      expect(
        parse({'internalDate': '1', 'payload': <String, Object?>{}}),
        isNull,
      );
    });

    test('a header with no name or value still parses', () {
      final json = gmailMessage(
        'm6',
        payload: {
          'mimeType': 'text/plain',
          'headers': [
            <String, Object?>{},
            {'name': 'From', 'value': 'A <A@B.co>'},
          ],
          'body': {'data': b64('x')},
        },
      );
      expect(parse(json)!.from, 'a@b.co');
    });

    test('numeric entities that are not characters stay as written', () {
      expect(
        htmlToText('a &#0; &#99999999; &#xZZ; b'),
        'a &#0; &#99999999; &#xZZ; b',
      );
    });
  });

  group('requests', () {
    GmailClient clientFor(FakeGmail gmail, {List<Duration>? waits}) =>
        GmailClient(gmail.client, delay: (d) async => waits?.add(d));

    test('list pages and get sends the bearer token', () async {
      final gmail = FakeGmail()
        ..add(gmailMessage('a', plain: 'x'))
        ..add(gmailMessage('b', plain: 'y'));
      final client = clientFor(gmail);
      final first = await client.list('tok', 'from:(a)', pageSize: 1);
      expect(first.ids, ['a']);
      final second = await client.list(
        'tok',
        'from:(a)',
        pageToken: first.nextPageToken,
        pageSize: 1,
      );
      expect(second.ids, ['b']);
      expect(second.nextPageToken, isNull);
      expect(gmail.lists.first.queryParameters['q'], 'from:(a)');
      final mail = await client.get('tok', 'a');
      expect(mail!.body.reveal(), 'x');
      expect(gmail.requests.last.queryParameters['format'], 'full');
    });

    test('an empty list has no ids', () async {
      final page = await clientFor(FakeGmail()).list('tok', 'q');
      expect(page.ids, isEmpty);
    });

    test('401 and a plain 403 mean the token is refused', () async {
      final gmail = FakeGmail();
      await expectLater(
        clientFor(gmail).list('bad', 'q'),
        throwsA(isA<GmailAuthError>()),
      );
      gmail.override = (_) =>
          http.Response('{"error":{"errors":[{"reason":"forbidden"}]}}', 403);
      await expectLater(
        clientFor(gmail).get('tok', 'a'),
        throwsA(isA<GmailAuthError>()),
      );
    });

    test('a disabled API or missing scope is a config error', () async {
      final gmail = FakeGmail();
      for (final reason in ['accessNotConfigured', 'insufficientPermissions']) {
        gmail.override = (_) =>
            http.Response('{"error":{"errors":[{"reason":"$reason"}]}}', 403);
        await expectLater(
          clientFor(gmail).list('tok', 'q'),
          throwsA(isA<GmailConfigError>()),
        );
      }
    });

    test('a message deleted since the list is skipped', () async {
      expect(await clientFor(FakeGmail()).get('tok', 'gone'), isNull);
    });

    test('429 backs off then stops', () async {
      final gmail = FakeGmail()..override = (_) => http.Response('', 429);
      final waits = <Duration>[];
      await expectLater(
        clientFor(gmail, waits: waits).list('tok', 'q'),
        throwsA(isA<GmailQuotaStop>()),
      );
      expect(waits, gmailBackoff);
      expect(gmail.requests, hasLength(gmailBackoff.length + 1));
    });

    test('a 429 that clears is retried; a rate-limit 403 counts', () async {
      final gmail = FakeGmail()..add(gmailMessage('a', plain: 'x'));
      var calls = 0;
      gmail.override = (_) {
        calls++;
        if (calls == 1) return http.Response('', 429);
        if (calls == 2) {
          return http.Response(
            '{"error":{"errors":[{"reason":"userRateLimitExceeded"}]}}',
            403,
          );
        }
        return null;
      };
      final waits = <Duration>[];
      final page = await clientFor(gmail, waits: waits).list('tok', 'q');
      expect(page.ids, ['a']);
      expect(waits, [gmailBackoff[0], gmailBackoff[1]]);
    });

    test('other statuses fail with the status only', () async {
      final gmail = FakeGmail()..override = (_) => http.Response('secret', 500);
      await expectLater(
        clientFor(gmail).list('tok', 'q'),
        throwsA(isA<GmailFailure>().having((e) => e.status, 'status', 500)),
      );
    });

    test('profile() gives the address and the historyId, or nulls', () async {
      final gmail = FakeGmail()..historyId = '4242';
      final client = clientFor(gmail);
      final p = await client.profile('tok');
      expect((p.email, p.historyId), ('asha@example.com', '4242'));
      gmail
        ..profile = null
        ..historyId = null;
      final none = await client.profile('tok');
      expect((none.email, none.historyId), (null, null));
    });

    test('the profile names the mailbox the token opens', () async {
      final gmail = FakeGmail()..profile = 'Asha@Example.com';
      final client = clientFor(gmail);
      expect(await client.opensMailbox('tok', 'asha@example.com'), isTrue);
      expect(await client.opensMailbox('tok', 'other@example.com'), isFalse);
      gmail.profile = null;
      expect(await client.opensMailbox('tok', 'asha@example.com'), isFalse);
      expect(
        '${gmail.requests.first}',
        'https://gmail.googleapis.com/gmail/v1/users/me/profile',
      );
    });

    test('a token is revoked at Google, sent in the body', () async {
      final gmail = FakeGmail();
      expect(await clientFor(gmail).revokeToken('tok'), isTrue);
      expect(gmail.revoked, ['tok']);
      expect(
        '${gmail.requests.single}',
        'https://oauth2.googleapis.com/revoke',
      );
      gmail.override = (_) => http.Response('', 400);
      expect(await clientFor(gmail).revokeToken('tok'), isFalse);
    });

    test('network errors are retried, then mean offline', () async {
      for (final error in <Object>[
        const SocketException('x'),
        http.ClientException('x'),
        TimeoutException('x'),
      ]) {
        var calls = 0;
        final waits = <Duration>[];
        final client = GmailClient(
          MockClient((_) async {
            calls++;
            throw error;
          }),
          delay: (d) async => waits.add(d),
        );
        await expectLater(
          client.list('tok', 'q'),
          throwsA(isA<GmailOffline>()),
        );
        expect(waits, gmailBackoff);
        expect(calls, gmailBackoff.length + 1);
      }
    });

    test('a request that never completes times out and is retried', () async {
      var calls = 0;
      final waits = <Duration>[];
      final client = GmailClient(
        MockClient((_) async {
          if (++calls == 1) return Completer<http.Response>().future;
          return http.Response('{"emailAddress":"a@b.c","historyId":"1"}', 200);
        }),
        delay: (d) async => waits.add(d),
        requestTimeout: const Duration(milliseconds: 10),
      );
      final p = await client.profile('tok');
      expect(p.email, 'a@b.c');
      expect(calls, 2);
      expect(waits, [gmailBackoff.first]);
    });

    test('a dropped connection on get succeeds on the retry', () async {
      for (final error in <Object>[
        http.ClientException('x'),
        const SocketException('x'),
      ]) {
        final gmail = FakeGmail()..add(gmailMessage('a', plain: 'x'));
        var calls = 0;
        gmail.override = (_) => calls++ == 0 ? throw error : null;
        final waits = <Duration>[];
        final mail = await clientFor(gmail, waits: waits).get('tok', 'a');
        expect(mail!.messageId, 'a');
        expect(waits, [gmailBackoff.first]);
      }
    });

    test('the back-off is 1, 2, 4 then 8 seconds', () {
      expect(gmailBackoff, const [
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 4),
        Duration(seconds: 8),
      ]);
    });

    test('never more than gmailMaxInFlight requests at once', () async {
      var inFlight = 0;
      var peak = 0;
      final gmail = FakeGmail();
      for (var i = 0; i < 30; i++) {
        gmail.add(gmailMessage('m$i', plain: 'x'));
      }
      gmail.hold = (_) async {
        inFlight++;
        if (inFlight > peak) peak = inFlight;
        await Future<void>.delayed(const Duration(milliseconds: 2));
        inFlight--;
      };
      final client = clientFor(gmail);
      final got = await Future.wait([
        for (var i = 0; i < 30; i++) client.get('tok', 'm$i'),
      ]);
      expect(got.nonNulls, hasLength(30));
      expect(peak, gmailMaxInFlight);
    });

    test('an error that is not a network error is not retried', () async {
      var calls = 0;
      final client = GmailClient(
        MockClient((_) async {
          calls++;
          throw StateError('x');
        }),
        delay: (_) async {},
      );
      await expectLater(client.list('tok', 'q'), throwsStateError);
      expect(calls, 1);
    });
  });
  test('only the address of the sender is read, never a display name', () {
    expect(
      fromAddress('"<alerts@jkb.bank.in>" <evil@gmail.com>'),
      'evil@gmail.com',
    );
    expect(
      fromAddress('<evil@gmail.com> (<alerts@jkb.bank.in>)'),
      'evil@gmail.com',
    );
    expect(fromAddress(r'"a\"<x@y.in>" <Evil@gmail.com>'), 'evil@gmail.com');
    expect(fromAddress('Bank <Alerts@JKB.bank.in>'), 'alerts@jkb.bank.in');
    expect(fromAddress(' a@b.co '), 'a@b.co');
  });

  test('a header with more than one address or left open is refused', () {
    for (final header in [
      '<evil@gmail.com> (a (b) <alerts@jkb.bank.in>)',
      r'<evil@gmail.com> (a \) <alerts@jkb.bank.in>)',
    ]) {
      expect(fromAddress(header), 'evil@gmail.com', reason: header);
    }
    for (final header in [
      '<evil@gmail.com> "<alerts@jkb.bank.in>',
      '<evil@gmail.com>, <alerts@jkb.bank.in>',
      '<evil@gmail.com> (<alerts@jkb.bank.in>',
      'evil@gmail.com, alerts@jkb.bank.in',
      'evil@gmail.com <alerts@jkb.bank.in>',
      '<alerts@jkb.bank.in',
      'alerts@jkb.bank.in>',
    ]) {
      expect(fromAddress(header), isEmpty, reason: header);
    }
    expect(fromAddress('alerts@jkb.bank.in (J&K Bank)'), 'alerts@jkb.bank.in');
    expect(fromAddress('"J&K Bank" alerts@jkb.bank.in'), 'alerts@jkb.bank.in');
    // A quoted part of the address is never dropped to make another address.
    for (final header in [
      'alerts@"evil."jkb.bank.in',
      '"evil"alerts@jkb.bank.in',
      '<alerts@"evil."jkb.bank.in>',
      'Bank <"evil"alerts@jkb.bank.in>',
    ]) {
      expect(fromAddress(header), isEmpty, reason: header);
    }
  });

  test('a display name that is the address itself is fine', () {
    expect(
      fromAddress('alerts@jkb.bank.in <Alerts@jkb.bank.in>'),
      'alerts@jkb.bank.in',
    );
  });
}
