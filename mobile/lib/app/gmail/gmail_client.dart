import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:http/http.dart' as http;

/// The OAuth scope Fincy asks for: read-only access to the mailbox.
const gmailReadonlyScope = 'https://www.googleapis.com/auth/gmail.readonly';

/// Gmail refused the token: it expired or the user revoked consent.
class GmailAuthError implements Exception {
  const GmailAuthError();
}

/// Gmail answers, but the project cannot use it: the Gmail API is off in the
/// Google Cloud project, or the grant lacks the scope. Reconnecting does not
/// help.
class GmailConfigError implements Exception {
  const GmailConfigError();
}

/// The phone could not reach Gmail.
class GmailOffline implements Exception {
  const GmailOffline();
}

/// Gmail kept answering 429 after the back-off; the run stops.
class GmailQuotaStop implements Exception {
  const GmailQuotaStop();
}

/// A background run used up its time budget; the call (or the wait before a
/// retry) did not start.
class GmailBudgetSpent implements Exception {
  const GmailBudgetSpent();
}

/// Any other failure; [status] is the HTTP status. Never carries mail text.
class GmailFailure implements Exception {
  const GmailFailure(this.status);

  final int status;
}

/// One page of message ids, newest first.
class GmailPage {
  const GmailPage(this.ids, this.nextPageToken);

  final List<String> ids;
  final String? nextPageToken;
}

/// Waits before a retry; replaced in tests.
typedef GmailDelay = Future<void> Function(Duration d);

/// Waits before each retry after a 429 or a dropped connection. The last
/// wait is 8 s: Gmail's per-user quota is counted per second, and a storm of
/// 429s needs a few quiet seconds before the next try can pass.
const gmailBackoff = [
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
];

/// The longest one Gmail request may take. A hung connection then counts as
/// a dropped one: it is retried after the back-off, within a background run's
/// budget.
const gmailRequestTimeout = Duration(seconds: 15);

/// The most Gmail requests in flight at once, across the whole client.
/// Gmail allows 250 quota units per second per user and `messages.get` and
/// `messages.list` cost 5 units each: about 50 calls a second. 8 at once
/// stays well under that on a phone connection.
const gmailMaxInFlight = 8;

const _base = 'https://gmail.googleapis.com/gmail/v1/users/me/messages';
const _profile = 'https://gmail.googleapis.com/gmail/v1/users/me/profile';
const _revoke = 'https://oauth2.googleapis.com/revoke';

/// The Gmail REST calls Fincy needs, over plain `http`, and Google's token
/// revoke. Mail text lives in memory only: it is returned to the caller and
/// never logged or stored.
class GmailClient {
  GmailClient(
    this._http, {
    GmailDelay delay = Future.delayed,
    Duration requestTimeout = gmailRequestTimeout,
  }) : _delay = delay,
       _timeout = requestTimeout;

  final http.Client _http;
  final Duration _timeout;
  final GmailDelay _delay;
  final _gate = _Gate(gmailMaxInFlight);

  /// One page of ids matching [q], newest first (Gmail's order).
  ///
  /// With [expired], a retry wait that would start after it answers true
  /// throws [GmailBudgetSpent] instead (a background run's time budget).
  Future<GmailPage> list(
    String token,
    String q, {
    String? pageToken,
    int pageSize = 100,
    bool Function()? expired,
  }) async {
    final uri = Uri.parse(_base).replace(
      queryParameters: {
        'q': q,
        'maxResults': '$pageSize',
        'pageToken': ?pageToken,
      },
    );
    final json = (await _getJson(uri, token, expired: expired))!;
    final messages = json['messages'] as List<Object?>? ?? const [];
    return GmailPage([
      for (final m in messages) (m! as Map<String, Object?>)['id']! as String,
    ], json['nextPageToken'] as String?);
  }

  /// The message [id] as an [IncomingEmail]; null when it has no readable
  /// sender, date or body.
  Future<IncomingEmail?> get(
    String token,
    String id, {
    bool Function()? expired,
  }) async {
    final uri = Uri.parse(
      '$_base/${Uri.encodeComponent(id)}',
    ).replace(queryParameters: {'format': 'full'});
    final json = await _getJson(uri, token, missingOk: true, expired: expired);
    return json == null ? null : parseGmailMessage(json);
  }

  /// Whether [token] opens the mailbox [email] (any case). The background
  /// token comes from Google's account-less client, which may answer for
  /// another account on the phone, so it is checked before any mail is read.
  Future<bool> opensMailbox(
    String token,
    String email, {
    bool Function()? expired,
  }) async {
    final address = (await profile(token, expired: expired)).email;
    return address != null && address.toLowerCase() == email.toLowerCase();
  }

  /// The mailbox [token] opens: its address and its current `historyId`
  /// (Gmail's change counter, one cheap call). Each is null when absent.
  Future<({String? email, String? historyId})> profile(
    String token, {
    bool Function()? expired,
  }) async {
    final json = (await _getJson(
      Uri.parse(_profile),
      token,
      expired: expired,
    ))!;
    return (
      email: json['emailAddress'] as String?,
      historyId: json['historyId'] as String?,
    );
  }

  /// Revokes [token] and the grant behind it at Google. The token goes in
  /// the body, not the URL. True only when Google confirmed it.
  Future<bool> revokeToken(String token) async {
    final res = await _http.post(Uri.parse(_revoke), body: {'token': token});
    return res.statusCode == 200;
  }

  /// The JSON body. With [missingOk] a 404 gives null (a deleted message).
  Future<Map<String, Object?>?> _getJson(
    Uri uri,
    String token, {
    bool missingOk = false,
    bool Function()? expired,
  }) async {
    for (var attempt = 0; ; attempt++) {
      final http.Response res;
      try {
        res = await _gate.run(
          () => _http
              .get(uri, headers: {'Authorization': 'Bearer $token'})
              .timeout(_timeout),
        );
      } on Object catch (e) {
        if (e is! SocketException &&
            e is! http.ClientException &&
            e is! TimeoutException) {
          rethrow;
        }
        // A dropped connection: wait and try again before giving up.
        if (attempt >= gmailBackoff.length) throw const GmailOffline();
        if (expired?.call() ?? false) throw const GmailBudgetSpent();
        await _delay(gmailBackoff[attempt]);
        continue;
      }
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, Object?>;
      }
      if (_rateLimited(res)) {
        if (attempt >= gmailBackoff.length) throw const GmailQuotaStop();
        if (expired?.call() ?? false) throw const GmailBudgetSpent();
        await _delay(gmailBackoff[attempt]);
        continue;
      }
      if (res.statusCode == 404 && missingOk) return null;
      if (res.statusCode == 403 && _configProblem(res)) {
        throw const GmailConfigError();
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const GmailAuthError();
      }
      throw GmailFailure(res.statusCode);
    }
  }
}

/// Lets at most [_limit] calls run at once; the rest wait their turn. The
/// slot is held only while the call runs, not during a back-off wait.
class _Gate {
  _Gate(this._limit);

  final int _limit;
  int _used = 0;
  final _waiting = Queue<Completer<void>>();

  Future<T> run<T>(Future<T> Function() call) async {
    if (_used < _limit) {
      _used++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await call();
    } finally {
      if (_waiting.isEmpty) {
        _used--;
      } else {
        // Hand the slot straight to the next caller.
        _waiting.removeFirst().complete();
      }
    }
  }
}

/// A 429, or a 403 whose reason names a rate limit (Gmail sends both).
bool _rateLimited(http.Response res) {
  if (res.statusCode == 429) return true;
  if (res.statusCode != 403) return false;
  return res.body.contains('ateLimitExceeded');
}

/// A 403 that no re-consent fixes: the API is disabled or the scope missing.
bool _configProblem(http.Response res) =>
    res.body.contains('accessNotConfigured') ||
    res.body.contains('insufficientPermissions');

/// Turns a `messages.get?format=full` body into an [IncomingEmail].
IncomingEmail? parseGmailMessage(Map<String, Object?> json) {
  final id = json['id'];
  final millis = int.tryParse('${json['internalDate']}');
  final payload = json['payload'];
  if (id is! String || millis == null || payload is! Map<String, Object?>) {
    return null;
  }
  final headers = <String, String>{};
  for (final h in payload['headers'] as List<Object?>? ?? const []) {
    final m = h! as Map<String, Object?>;
    headers.putIfAbsent(
      (m['name'] as String? ?? '').toLowerCase(),
      () => m['value'] as String? ?? '',
    );
  }
  final from = fromAddress(headers['from'] ?? '');
  final text = _bodyText(payload);
  if (from.isEmpty || text == null) return null;
  return IncomingEmail(
    messageId: id,
    from: from,
    subject: RawText(headers['subject'] ?? ''),
    body: RawText(text),
    receivedAt: DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
  );
}

/// The one address in a `From` header (`Name <a@b.c>` or `a@b.c`),
/// lower-case. Quoted names and comments, nested ones too, are never read as
/// it. Empty when the header holds more than one address or leaves a quote,
/// comment or bracket open, or when a quote is part of the address itself: a
/// header built to pass as a bank's.
String fromAddress(String header) {
  final bare = StringBuffer();
  final angles = <StringBuffer>[];
  var comments = 0;
  var quoted = false;
  var angled = false;
  var escaped = false;
  for (final char in header.split('')) {
    if (escaped) {
      escaped = false;
    } else if (char == r'\' && (quoted || comments > 0)) {
      escaped = true;
    } else if (quoted) {
      quoted = char != '"';
    } else if (comments > 0) {
      if (char == '(') comments++;
      if (char == ')') comments--;
    } else if (char == '"') {
      quoted = true;
      // Marks where the quote stood: dropping it could make another address.
      (angled ? angles.last : bare).write('"');
    } else if (char == '(') {
      comments = 1;
    } else if (char == '<') {
      if (angled) return '';
      angled = true;
      angles.add(StringBuffer());
    } else if (char == '>') {
      if (!angled) return '';
      angled = false;
    } else if (char == ')') {
      return '';
    } else {
      (angled ? angles.last : bare).write(char);
    }
  }
  if (quoted || comments > 0 || angled || angles.length > 1) return '';
  // Beside `<a@b.c>` there is only a name, which holds no other address.
  final outside = bare.toString().replaceFirst(RegExp(r'^\s*"\s+'), '').trim();
  final address = angles.isEmpty ? outside : angles.single.toString().trim();
  if (angles.isNotEmpty &&
      outside.contains('@') &&
      outside.toLowerCase() != address.toLowerCase()) {
    return '';
  }
  return address.contains(RegExp(r'[\s,;"]')) ? '' : address.toLowerCase();
}

/// The readable body: every `text/plain` part joined when any has text, else the first
/// `text/html` part converted to text.
String? _bodyText(Map<String, Object?> payload) {
  final plains = <String>[];
  String? html;
  void walk(Map<String, Object?> part) {
    final type = (part['mimeType'] as String? ?? '').toLowerCase();
    final attachment = (part['filename'] as String? ?? '').isNotEmpty;
    final data = (part['body'] as Map<String, Object?>?)?['data'];
    if (!attachment && data is String && data.isNotEmpty) {
      if (type == 'text/plain') plains.add(_decode(data, _charset(part)));
      if (type == 'text/html') html ??= _decode(data, _charset(part));
    }
    for (final child in part['parts'] as List<Object?>? ?? const []) {
      walk(child! as Map<String, Object?>);
    }
  }

  walk(payload);
  final p = plains.join('\n');
  if (p.trim().isNotEmpty) return p;
  final h = html;
  return h == null ? null : htmlToText(h);
}

final _charsetParam = RegExp(
  r'charset\s*=\s*"?([^";\s]+)',
  caseSensitive: false,
);

/// The `charset` of a part's Content-Type header, lower-case, or null.
String? _charset(Map<String, Object?> part) {
  for (final h in part['headers'] as List<Object?>? ?? const []) {
    final m = h! as Map<String, Object?>;
    if ((m['name'] as String? ?? '').toLowerCase() == 'content-type') {
      return _charsetParam
          .firstMatch(m['value'] as String? ?? '')
          ?.group(1)
          ?.toLowerCase();
    }
  }
  return null;
}

/// Base64url without or with padding, decoded with [charset]: ISO-8859-1,
/// Latin-1 and Windows-1252 as Latin-1, anything else as UTF-8.
String _decode(String data, String? charset) {
  final bytes = base64Url.decode(base64.normalize(data));
  return switch (charset) {
    'iso-8859-1' || 'latin1' || 'windows-1252' => latin1.decode(bytes),
    _ => utf8.decode(bytes, allowMalformed: true),
  };
}

final _dropped = RegExp(
  r'<(script|style)\b[^>]*>.*?</\1\s*>',
  caseSensitive: false,
  dotAll: true,
);
final _breaks = RegExp(
  r'<\s*/?\s*(br|p|div|tr|li|table|h[1-6])\b[^>]*>',
  caseSensitive: false,
);
final _tags = RegExp(r'<[^>]*>');
final _entity = RegExp(r'&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);');
final _space = RegExp(r'\s+');

const _named = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

/// HTML to plain text: scripts, styles and tags go, block tags become
/// spaces, entities are decoded and white space is collapsed.
String htmlToText(String html) {
  final text = html
      .replaceAll(_dropped, ' ')
      .replaceAll(_breaks, ' ')
      .replaceAll(_tags, '')
      .replaceAllMapped(_entity, (m) {
        final e = m.group(1)!;
        if (e.startsWith('#')) {
          final code = int.tryParse(
            e.length > 1 && (e[1] == 'x' || e[1] == 'X')
                ? '0x${e.substring(2)}'
                : e.substring(1),
          );
          return code == null || code <= 0 || code > 0x10FFFF
              ? m.group(0)!
              : String.fromCharCode(code);
        }
        return _named[e] ?? m.group(0)!;
      });
  return text.replaceAll(_space, ' ').trim();
}
