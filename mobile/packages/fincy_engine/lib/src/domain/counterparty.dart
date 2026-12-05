import 'package:meta/meta.dart';

/// A merchant or person name, normalised. Never holds long digit runs, which
/// could be account or card numbers copied from the message.
final class CounterpartyName {
  const CounterpartyName._(this.value);

  final String value;

  static final RegExp _longDigits = RegExp(r'\d{5,}');

  @internal
  static CounterpartyName? tryFrom(String raw) {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty || name.length > 64) return null;
    if (_longDigits.hasMatch(name)) return null;
    return CounterpartyName._(name);
  }
}

final class UpiId {
  const UpiId._(this.value);

  final String value;

  static final RegExp _shape = RegExp(r'^[a-z0-9._-]{2,256}@[a-z]{2,64}$');

  static UpiId? tryParse(String raw) {
    final id = raw.toLowerCase();
    return _shape.hasMatch(id) ? UpiId._(id) : null;
  }
}
