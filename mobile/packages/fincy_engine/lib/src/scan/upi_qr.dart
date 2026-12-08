import '../domain/money.dart';

/// What a scanned UPI QR says about the payee.
final class UpiQr {
  const UpiQr({
    required this.uri,
    required this.payeeAddress,
    this.payeeName,
    this.mcc,
    this.amount,
  });

  /// The `upi://pay?...` string to hand to a UPI app: the scanned text
  /// unchanged for a UPI URI, built from the fields for a Bharat QR.
  final String uri;

  /// `pa`: the payee's UPI ID.
  final String payeeAddress;

  /// `pn`: the payee's name.
  final String? payeeName;

  /// `mc`: four digits. `0000` is a person; null when the QR has none.
  final String? mcc;

  /// `am`: set only when the QR fixes the amount.
  final Paise? amount;
}

final _upiId = RegExp(r'^[A-Za-z0-9.\-_]{2,256}@[A-Za-z][A-Za-z0-9]{2,64}$');
bool _isControl(int rune) => rune < 0x20 || rune == 0x7F;

final _fourDigits = RegExp(r'^\d{4}$');
final _twoDigits = RegExp(r'^\d\d$');
final _paramKey = RegExp(r'^[A-Za-z0-9]+$');

/// Reads a UPI URI (`upi://pay?pa=...`, any scheme case, URL-encoded) or a
/// Bharat QR (EMV) string. Null for anything else, for an invalid UPI ID or
/// MCC, for a fragment, a repeated parameter, a parameter name that is not
/// letters and digits, or a control character in a UPI URI, and
/// for a Bharat QR whose CRC is missing or does not match.
UpiQr? parseUpiQr(String raw) {
  final text = raw.trim();
  if (text.toLowerCase().startsWith('upi://')) return _fromUri(text);
  if (text.startsWith('000201')) return _fromBharatQr(text);
  return null;
}

UpiQr? _fromUri(String text) {
  final Uri uri;
  try {
    uri = Uri.parse(text);
  } on FormatException {
    return null;
  }
  if (uri.host.toLowerCase() != 'pay' || uri.userInfo.isNotEmpty) return null;
  // The scanned text is forwarded unchanged, so what Fincy records must be
  // what the UPI app reads: a fragment, an odd key, a repeated key (in any
  // case) or a control character is refused rather than resolved.
  if (uri.hasFragment) return null;
  final params = <String, String>{};
  for (final e in uri.queryParametersAll.entries) {
    if (!_paramKey.hasMatch(e.key)) return null;
    final key = e.key.toLowerCase();
    if (e.value.length > 1 || params.containsKey(key)) return null;
    if (e.value.single.runes.any(_isControl)) return null;
    params[key] = e.value.single;
  }
  return _build(
    uri: text,
    pa: params['pa'],
    pn: params['pn'],
    mc: params['mc'],
    am: params['am'],
  );
}

UpiQr? _build({
  required String uri,
  required String? pa,
  required String? pn,
  required String? mc,
  required String? am,
}) {
  final address = pa?.trim();
  if (address == null || !_upiId.hasMatch(address)) return null;
  final code = mc?.trim();
  if (code != null && code.isNotEmpty && !_fourDigits.hasMatch(code)) {
    return null;
  }
  final name = pn?.trim();
  final amount = am == null ? null : Paise.tryParseRupees(am.trim());
  return UpiQr(
    uri: uri,
    payeeAddress: address,
    payeeName: name == null || name.isEmpty ? null : name,
    mcc: code == null || code.isEmpty ? null : code,
    amount: amount != null && amount.value > 0 ? amount : null,
  );
}

/// Merchant account templates, where a UPI VPA may sit.
const _firstAccountTag = 26;
const _lastAccountTag = 51;

UpiQr? _fromBharatQr(String text) {
  final tags = _readTlv(text);
  if (tags == null) return null;
  final crc = tags['63'];
  if (crc == null || !_crcMatches(text, crc)) return null;
  String? pa;
  for (
    var tag = _firstAccountTag;
    tag <= _lastAccountTag && pa == null;
    tag++
  ) {
    final inner = tags['$tag'];
    if (inner == null) continue;
    final subs = _readTlv(inner);
    for (final value in subs?.values ?? const <String>[]) {
      if (value.contains('@')) {
        pa = value;
        break;
      }
    }
  }
  final extra = tags['62'] == null ? null : _readTlv(tags['62']!);
  final mc = tags['52'];
  final pn = tags['59'];
  final am = tags['54'];
  final tr = extra?['05'];
  final built = _build(uri: '', pa: pa, pn: pn, mc: mc, am: am);
  if (built == null) return null;
  final query = [
    'pa=${Uri.encodeQueryComponent(built.payeeAddress)}',
    if (built.payeeName != null)
      'pn=${Uri.encodeQueryComponent(built.payeeName!)}',
    if (built.mcc != null) 'mc=${built.mcc}',
    if (built.amount != null) 'am=${_rupees(built.amount!)}',
    if (tr != null && tr.isNotEmpty) 'tr=${Uri.encodeQueryComponent(tr)}',
    'cu=INR',
  ].join('&');
  return UpiQr(
    uri: 'upi://pay?$query',
    payeeAddress: built.payeeAddress,
    payeeName: built.payeeName,
    mcc: built.mcc,
    amount: built.amount,
  );
}

String _rupees(Paise p) {
  final paise = (p.value % 100).toString().padLeft(2, '0');
  return '${p.value ~/ 100}.$paise';
}

/// Tag-length-value fields with 2-digit tags and lengths; the first
/// occurrence of a tag wins. Null if the text is not well formed.
Map<String, String>? _readTlv(String text) {
  final out = <String, String>{};
  var i = 0;
  while (i < text.length) {
    if (i + 4 > text.length) return null;
    final tag = text.substring(i, i + 2);
    final digits = text.substring(i + 2, i + 4);
    if (!_twoDigits.hasMatch(digits)) return null;
    final length = int.parse(digits);
    if (i + 4 + length > text.length) return null;
    out.putIfAbsent(tag, () => text.substring(i + 4, i + 4 + length));
    i += 4 + length;
  }
  return out;
}

/// CRC-16/CCITT-FALSE over everything up to and including the `6304` that
/// starts the CRC field, compared with the 4 hex digits in [crc].
bool _crcMatches(String text, String crc) {
  final end = text.lastIndexOf('6304');
  if (end < 0 || crc.length != 4) return false;
  var sum = 0xFFFF;
  for (final unit in text.substring(0, end + 4).codeUnits) {
    sum ^= unit << 8;
    for (var bit = 0; bit < 8; bit++) {
      sum = (sum & 0x8000) != 0
          ? ((sum << 1) ^ 0x1021) & 0xFFFF
          : (sum << 1) & 0xFFFF;
    }
  }
  return sum.toRadixString(16).padLeft(4, '0').toUpperCase() ==
      crc.toUpperCase();
}
