/// Why a request failed, as far as the user can act on it.
enum ApiErrorKind {
  /// The phone has no connection (socket, DNS, host lookup).
  offline,

  /// The phone may be online but Fincy did not answer properly: a timeout, a
  /// 5xx, a failed TLS handshake.
  unreachable,

  /// Anything else: the server answered with a client error, or the failure
  /// was local (a session that could not be read).
  other,
}

/// A request the server answered with an error, or that never got an answer.
/// Carries the status and the server's short error code only, never a body:
/// a body can hold tokens or personal data.
class ApiException implements Exception {
  const ApiException(this.status, {this.code, this.settlementId});

  /// No connection at all.
  const ApiException.offline()
    : status = 0,
      code = 'offline',
      settlementId = null;

  /// A timeout or another failure with no usable answer.
  const ApiException.unreachable()
    : status = 0,
      code = 'unreachable',
      settlementId = null;

  /// The local session could not be read. Not a network problem.
  const ApiException.storage()
    : status = 0,
      code = 'storage',
      settlementId = null;

  /// The [code] when the server refused the session and its refresh too: the
  /// user is signed out.
  static const sessionEnded = 'session_ended';

  /// The HTTP status, or 0 when there was no response.
  final int status;

  /// The `error` field of the server's JSON, such as `split_limit`.
  final String? code;

  /// With `client_id_reused` on a settle-up: the one saved under that id.
  final String? settlementId;

  ApiErrorKind get kind {
    if (code == 'offline') return ApiErrorKind.offline;
    if (code == 'unreachable' || status >= 500) {
      return ApiErrorKind.unreachable;
    }
    return ApiErrorKind.other;
  }

  /// True for [ApiErrorKind.offline] and [ApiErrorKind.unreachable].
  bool get isNetwork => kind != ApiErrorKind.other;

  /// The request got no response at all (offline, timeout), as against a
  /// server that answered with an error.
  bool get noAnswer => isNetwork && status == 0;

  @override
  String toString() => 'ApiException($status, $code)';
}
