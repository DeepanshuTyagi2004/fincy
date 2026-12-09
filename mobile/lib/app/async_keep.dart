import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `when` for a settled-gated value (#115): while it reloads (the provider
/// rebuilt during a read), the previous data stays on screen and [loading]
/// shows only when there is no data yet (the first read). Errors show as
/// `when` shows them.
///
/// Use it instead of `when` on every provider that awaits `untilSettled` or
/// watches `ledgerProvider` (COMMON_FOOTSHOTS.md).
extension AsyncKeepData<T> on AsyncValue<T> {
  R whenKept<R>({
    required R Function(T data) data,
    required R Function(Object error, StackTrace stackTrace) error,
    required R Function() loading,
  }) {
    if (isLoading && hasValue) return data(requireValue);
    return when(data: data, error: error, loading: loading);
  }
}
