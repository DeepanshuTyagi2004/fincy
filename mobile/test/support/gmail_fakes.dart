import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/gmail/gmail_authorizer.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Base64url without padding, as Gmail sends body data.
String b64(String text) =>
    base64Url.encode(utf8.encode(text)).replaceAll('=', '');

/// A `messages.get?format=full` body with synthetic text.
Map<String, Object?> gmailMessage(
  String id, {
  String from = 'HDFC Bank <alerts@hdfcbank.net>',
  String subject = 'Alert',
  String? plain,
  String? html,
  DateTime? at,
  Map<String, Object?>? payload,
}) {
  final parts = <Map<String, Object?>>[
    if (plain != null)
      {
        'mimeType': 'text/plain',
        'body': {'data': b64(plain)},
      },
    if (html != null)
      {
        'mimeType': 'text/html',
        'body': {'data': b64(html)},
      },
  ];
  return {
    'id': id,
    'internalDate':
        '${(at ?? DateTime.utc(2026, 12, 8, 4, 30)).millisecondsSinceEpoch}',
    'payload':
        payload ??
        {
          'mimeType': 'multipart/alternative',
          'headers': [
            {'name': 'From', 'value': from},
            {'name': 'Subject', 'value': subject},
          ],
          'parts': parts,
        },
  };
}

/// A parsed email for the engine, without going through Gmail JSON.
IncomingEmail emailOf(String id, String body) => IncomingEmail(
  messageId: id,
  from: 'alerts@hdfcbank.net',
  subject: RawText('Alert'),
  body: RawText(body),
  receivedAt: DateTime.utc(2026, 12, 8, 4, 30),
);

const debitBody =
    'Dear Customer,\nRs. 499.00 has been debited from account 1234 to VPA '
    'swiggy@icici on 08-12-26. Your UPI transaction reference number is '
    '634512345678.';

/// A fake Gmail REST API over [MockClient]. List answers [order] in pages of
/// the requested size; get answers [messages]; the profile answers [profile].
/// Google's token revoke endpoint records what it was sent in [revoked].
class FakeGmail {
  final messages = <String, Map<String, Object?>>{};
  final order = <String>[];
  final requests = <Uri>[];

  /// The mailbox the token opens, as `users/me/profile` reports it; null
  /// for a profile without an address.
  String? profile = 'asha@example.com';

  /// The mailbox's `historyId` as `users/me/profile` reports it; null for a
  /// profile without one. Tests bump it to say new mail arrived.
  String? historyId = 'h1';

  /// Tokens posted to `oauth2.googleapis.com/revoke`.
  final revoked = <String>[];

  /// Answers instead of the normal reply, for errors.
  http.Response? Function(Uri uri)? override;

  /// Awaited before each request is answered, to hold a run in flight.
  Future<void> Function(Uri uri)? hold;

  late final client = MockClient((request) async {
    requests.add(request.url);
    await hold?.call(request.url);
    final custom = override?.call(request.url);
    if (custom != null) return custom;
    if (request.url.host == 'oauth2.googleapis.com') {
      revoked.add(request.bodyFields['token']!);
      return http.Response('', 200);
    }
    if (request.headers['Authorization'] != 'Bearer tok') {
      return http.Response('{}', 401);
    }
    final id = request.url.pathSegments.last;
    if (id == 'profile') {
      return http.Response(
        jsonEncode({'emailAddress': ?profile, 'historyId': ?historyId}),
        200,
      );
    }
    if (id == 'messages') {
      final size = int.parse(request.url.queryParameters['maxResults']!);
      final from = int.parse(request.url.queryParameters['pageToken'] ?? '0');
      final q = request.url.queryParameters['q'] ?? '';
      final found = [
        for (final id in order)
          if (_matches(q, messages[id])) id,
      ];
      final ids = found.skip(from).take(size).toList();
      final next = from + size < found.length ? '${from + size}' : null;
      return http.Response(
        jsonEncode({
          if (ids.isNotEmpty)
            'messages': [
              for (final i in ids) {'id': i},
            ],
          'nextPageToken': ?next,
        }),
        200,
      );
    }
    final m = messages[id];
    return m == null
        ? http.Response('{}', 404)
        : http.Response(jsonEncode(m), 200);
  });

  /// Whether [q]'s `from:(…)` names the sender, as Gmail does: by address,
  /// domain or parent domain. A stand-in query with no domain (`from:(a)`)
  /// finds everything, and so does a mail with no From header.
  static bool _matches(String q, Map<String, Object?>? message) {
    final names =
        RegExp(r'from:\((.*?)\)').firstMatch(q)?[1]?.split(' OR ') ?? const [];
    if (names.every((n) => !n.contains('.'))) return true;
    final payload = message?['payload'] as Map<String, Object?>?;
    final headers = payload?['headers'] as List<Object?>? ?? const [];
    final from = headers
        .cast<Map<String, Object?>>()
        .where((h) => h['name'] == 'From')
        .map((h) => '${h['value']}'.toLowerCase())
        .firstOrNull;
    if (from == null) return true;
    final address = RegExp('<(.*)>').firstMatch(from)?[1] ?? from;
    return names.any(
      (n) => address == n || address.endsWith('@$n') || address.endsWith('.$n'),
    );
  }

  void add(Map<String, Object?> message) {
    final id = message['id']! as String;
    messages[id] = message;
    order.add(id);
  }

  Iterable<Uri> get profiles =>
      requests.where((u) => u.pathSegments.last == 'profile');

  Iterable<Uri> get lists =>
      requests.where((u) => u.pathSegments.last == 'messages');

  /// The list calls of one sender group. A run reads the long sender list in
  /// several queries, so one page here is one run.
  Iterable<Uri> get catchUps => lists.where(
    (u) => u.queryParameters['q']!.contains('alerts@hdfcbank.net'),
  );
}

class FakeGmailAuthorizer implements GmailAuthorizer {
  GmailGrant? grant = GmailGrant('asha@example.com', 'tok');
  String? token = 'tok';

  bool cancel = false;
  Object? linkError;
  Object? tokenError;
  Object? revokeError;
  Object? invalidateError;

  /// When set, [revoke] waits on it (never completes if nothing completes it).
  Completer<bool>? revokeHold;
  int links = 0;
  int revokes = 0;

  /// How many times a token was asked for without a screen.
  int tokenRequests = 0;

  /// What [revoke] reports: false when Google could not be asked.
  bool revoked = true;
  String? revokeFor;
  final invalidated = <String>[];

  @override
  Future<GmailGrant> link() async {
    links++;
    if (cancel) throw const GmailLinkCancelled();
    if (linkError != null) throw linkError!;
    return grant!;
  }

  @override
  Future<String?> silentToken() async {
    tokenRequests++;
    if (tokenError != null) throw tokenError!;
    return token;
  }

  @override
  Future<void> invalidate(String token) async {
    if (invalidateError != null) throw invalidateError!;
    invalidated.add(token);
  }

  @override
  Future<bool> revoke(String email) async {
    revokes++;
    revokeFor = email;
    if (revokeError != null) throw revokeError!;
    if (revokeHold != null) return revokeHold!.future;
    return revoked;
  }
}
