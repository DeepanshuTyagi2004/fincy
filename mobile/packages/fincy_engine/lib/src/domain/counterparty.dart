import 'package:meta/meta.dart';

/// A merchant or person name, normalised. Never holds long digit runs, which
/// could be account or card numbers copied from the message.
final class CounterpartyName {
  const CounterpartyName._(this.value);

  final String value;

  // 5+ digits, even split by single spaces or hyphens (card and phone numbers).
  static final RegExp _longDigits = RegExp(r'\d(?:[\s-]?\d){4,}');
  static final RegExp _whitespace = RegExp(r'\s+');

  @internal
  static CounterpartyName? tryFrom(String raw) {
    final name = raw.trim().replaceAll(_whitespace, ' ');
    if (name.isEmpty || name.length > 64) return null;
    if (_longDigits.hasMatch(name)) return null;
    return CounterpartyName._(name);
  }
}

/// A UPI address (`name@bank`), lower-cased. Only well-formed ids are kept.
final class UpiId {
  const UpiId._(this.value);

  final String value;

  static final RegExp _shape = RegExp(r'^[a-z0-9._-]{2,256}@[a-z]{2,64}$');

  static UpiId? tryParse(String raw) {
    final id = raw.toLowerCase();
    return _shape.hasMatch(id) ? UpiId._(id) : null;
  }
}
