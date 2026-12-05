import 'package:meta/meta.dart';

/// The only holder of message text. Its `toString` never shows the text and
/// it has no `toJson`, so it cannot leak into logs or storage by accident.
final class RawText {
  RawText(this._text);

  final String _text;

  int get length => _text.length;

  @internal
  String reveal() => _text;

  @override
  String toString() => 'RawText(length: $length)';
}
