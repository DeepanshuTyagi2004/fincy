/// A request the server answered with an error, or that never got an answer.
/// Carries the status and the server's short error code only, never a body:
/// a body can hold tokens or personal data.
class ApiException implements Exception {
  const ApiException(this.status, {this.code});

  /// A request that failed before any response (no network, timeout).
  const ApiException.network() : status = 0, code = 'network';

  /// The HTTP status, or 0 when there was no response.
  final int status;

  /// The `error` field of the server's JSON, such as `split_limit`.
  final String? code;

  bool get isNetwork => status == 0;

  @override
  String toString() => 'ApiException($status, $code)';
}
