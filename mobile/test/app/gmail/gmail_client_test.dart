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

    test('401 and a non-rate 403 mean the token is refused', () async {
      final gmail = FakeGmail();
      await expectLater(
        clientFor(gmail).list('bad', 'q'),
        throwsA(isA<GmailAuthError>()),
      );
      gmail.override = (_) => http.Response(
        '{"error":{"errors":[{"reason":"insufficientPermissions"}]}}',
        403,
      );
      await expectLater(
        clientFor(gmail).get('tok', 'a'),
        throwsA(isA<GmailAuthError>()),
      );
    });

    test('429 backs off then stops', () async {
      final gmail = FakeGmail()..override = (_) => http.Response('', 429);
      final waits = <Duration>[];
      await expectLater(
        clientFor(gmail, waits: waits).list('tok', 'q'),
        throwsA(isA<GmailQuotaStop>()),
      );
      expect(waits, gmailBackoff);
      expect(gmail.requests, hasLength(4));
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

    test('network errors mean offline', () async {
      for (final error in <Object>[
        const SocketException('x'),
        http.ClientException('x'),
        TimeoutException('x'),
      ]) {
        final client = GmailClient(MockClient((_) async => throw error));
        await expectLater(
          client.list('tok', 'q'),
          throwsA(isA<GmailOffline>()),
        );
      }
    });
  });
}
