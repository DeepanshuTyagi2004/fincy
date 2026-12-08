import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

String _tlv(String tag, String value) =>
    '$tag${value.length.toString().padLeft(2, '0')}$value';

int _crc(String text) {
  var sum = 0xFFFF;
  for (final unit in text.codeUnits) {
    sum ^= unit << 8;
    for (var i = 0; i < 8; i++) {
      sum = (sum & 0x8000) != 0 ? ((sum << 1) ^ 0x1021) & 0xFFFF : sum << 1;
      sum &= 0xFFFF;
    }
  }
  return sum;
}

/// A Bharat QR with a valid CRC; [fields] are the tags between 01 and 63.
String _bharat(List<String> fields, {String? crc}) {
  final body = '000201${fields.join()}6304';
  final check = crc ?? _crc(body).toRadixString(16).padLeft(4, '0');
  return '$body$check';
}

void main() {
  group('UPI URI', () {
    test('reads the fields and keeps the scanned text', () {
      const raw =
          'upi://pay?pa=shop.demo@okbank&pn=Demo%20Store&mc=5411&am=1,250.50&cu=INR&tr=T1';
      final qr = parseUpiQr(raw)!;
      expect(qr.uri, raw);
      expect(qr.payeeAddress, 'shop.demo@okbank');
      expect(qr.payeeName, 'Demo Store');
      expect(qr.mcc, '5411');
      expect(qr.amount, const Paise(125050));
    });

    test('accepts an upper-case scheme and upper-case keys', () {
      final qr = parseUpiQr(' UPI://pay?PA=a.b@bank&PN=Ravi+K ')!;
      expect(qr.payeeAddress, 'a.b@bank');
      expect(qr.payeeName, 'Ravi K');
    });

    test('a missing pn, mc or am is null', () {
      final qr = parseUpiQr('upi://pay?pa=a.b@bank')!;
      expect(qr.payeeName, isNull);
      expect(qr.mcc, isNull);
      expect(qr.amount, isNull);
    });

    test('blank pn and mc are null; mc 0000 is kept', () {
      final blank = parseUpiQr('upi://pay?pa=a.b@bank&pn=%20&mc=')!;
      expect(blank.payeeName, isNull);
      expect(blank.mcc, isNull);
      expect(parseUpiQr('upi://pay?pa=a.b@bank&mc=0000')!.mcc, '0000');
    });

    test('a bad or zero amount is treated as unknown', () {
      expect(parseUpiQr('upi://pay?pa=a.b@bank&am=abc')!.amount, isNull);
      expect(parseUpiQr('upi://pay?pa=a.b@bank&am=0')!.amount, isNull);
    });

    test('rejects an invalid pa, an invalid mc and a wrong action', () {
      expect(parseUpiQr('upi://pay?pn=NoAddress'), isNull);
      expect(parseUpiQr('upi://pay?pa=nobank'), isNull);
      expect(parseUpiQr('upi://pay?pa=a b@bank'), isNull);
      expect(parseUpiQr('upi://pay?pa=a.b@bank&mc=54'), isNull);
      expect(parseUpiQr('upi://pay?pa=a.b@bank&mc=abcd'), isNull);
      expect(parseUpiQr('upi://mandate?pa=a.b@bank'), isNull);
    });

    test('a repeated key, in any case, is refused', () {
      expect(parseUpiQr('upi://pay?pa=a.b@bank&pa=evil@bank'), isNull);
      expect(parseUpiQr('upi://pay?pa=evil@bank&PA=a.b@bank'), isNull);
    });

    test('a fragment hides nothing: the URI is refused', () {
      expect(parseUpiQr('upi://pay?pa=good@okaxis#&pa=evil@ybl'), isNull);
      expect(parseUpiQr('upi://pay?pa=good@okaxis#x'), isNull);
    });

    test('a key that is not letters and digits is refused', () {
      expect(parseUpiQr('upi://pay?pa=good@okaxis&pa%20=evil@ybl'), isNull);
      expect(parseUpiQr('upi://pay?pa=good@okaxis&p+a=evil@ybl'), isNull);
      expect(parseUpiQr('upi://pay?pa=good@okaxis&p-a=1'), isNull);
    });

    test('a signed merchant QR is accepted unchanged', () {
      const raw =
          'upi://pay?pa=shop@okaxis&pn=Shop&mc=5411&mid=M1&tid=T1&sign=Ab%2Bc%3D';
      expect(parseUpiQr(raw)!.uri, raw);
    });

    test('a control character in a value is refused', () {
      expect(parseUpiQr('upi://pay?pa=a.b@bank&pn=Demo%0AStore'), isNull);
      expect(parseUpiQr('upi://pay?pa=a.b@bank&pn=Demo%7FStore'), isNull);
    });

    test('extra parameters pass through and the URI is unchanged', () {
      const raw = 'upi://pay?pa=a.b@bank&mid=123&sign=AbC%3D&tid=9';
      final qr = parseUpiQr(raw)!;
      expect(qr.uri, raw);
      expect(qr.payeeAddress, 'a.b@bank');
    });

    test('other schemes are refused', () {
      for (final s in [
        'javascript:alert(1)',
        'intent://pay?pa=a.b@bank#Intent;end',
        'http://pay?pa=a.b@bank',
      ]) {
        expect(parseUpiQr(s), isNull);
      }
    });

    test('userinfo in the URI is refused', () {
      expect(parseUpiQr('upi://x@pay?pa=a.b@bank'), isNull);
    });

    test('an unparsable URI is not a UPI QR', () {
      expect(parseUpiQr('upi://[bad'), isNull);
    });
  });

  group('Bharat QR', () {
    String account(String vpa) =>
        _tlv('26', _tlv('00', 'A000000524') + _tlv('01', vpa));

    test('reads the VPA, MCC, name and amount', () {
      final raw = _bharat([
        _tlv('01', '12'),
        account('demo.shop@okbank'),
        _tlv('52', '5812'),
        _tlv('54', '99.50'),
        _tlv('59', 'Demo Cafe'),
        _tlv('62', _tlv('05', 'REF9')),
      ]);
      final qr = parseUpiQr(raw)!;
      expect(qr.payeeAddress, 'demo.shop@okbank');
      expect(qr.mcc, '5812');
      expect(qr.payeeName, 'Demo Cafe');
      expect(qr.amount, const Paise(9950));
      expect(
        qr.uri,
        'upi://pay?pa=demo.shop%40okbank&pn=Demo+Cafe&mc=5812&am=99.50'
        '&tr=REF9&cu=INR',
      );
    });

    test('finds the VPA in a later template and skips others', () {
      final raw = _bharat([
        _tlv('26', 'not a tlv'),
        _tlv('27', _tlv('00', 'no vpa here')),
        _tlv('28', _tlv('01', 'xy@okbank')),
        _tlv('52', '0000'),
      ]);
      final qr = parseUpiQr(raw)!;
      expect(qr.payeeAddress, 'xy@okbank');
      expect(qr.payeeName, isNull);
      expect(qr.uri, 'upi://pay?pa=xy%40okbank&mc=0000&cu=INR');
    });

    test('is rejected without a CRC field', () {
      final raw = '000201${account('demo.shop@okbank')}${_tlv('52', '5411')}';
      expect(parseUpiQr(raw), isNull);
    });

    test('rejects a CRC mismatch', () {
      final fields = [account('demo.shop@okbank'), _tlv('52', '5411')];
      expect(parseUpiQr(_bharat(fields, crc: '0000')), isNull);
      expect(parseUpiQr(_bharat(fields, crc: '12')), isNull);
    });

    test('rejects malformed TLV and a QR without a VPA', () {
      expect(parseUpiQr('0002012'), isNull);
      expect(parseUpiQr('000201zz04abcd'), isNull);
      expect(parseUpiQr('0002015299'), isNull);
      expect(parseUpiQr(_bharat([_tlv('52', '5411')])), isNull);
    });

    test('a signed or non-digit length is refused, never thrown', () {
      expect(parseUpiQr('00020126-1abc6304ABCD'), isNull);
      expect(parseUpiQr('00020126+4abcd6304ABCD'), isNull);
      expect(parseUpiQr('000201 2604abcd'), isNull);
    });

    test('an unlabelled sub-field is ignored when 62 is malformed', () {
      final raw = _bharat([account('demo.shop@okbank'), '62zz']);
      expect(parseUpiQr(raw), isNull);
    });
  });

  test('rejects QR codes that are not UPI', () {
    expect(parseUpiQr('https://example.com/pay?pa=a@b'), isNull);
    expect(parseUpiQr('hello'), isNull);
    expect(parseUpiQr(''), isNull);
  });

  test('MCC maps to a category, 0000 and unknown to null', () {
    expect(categoryForMcc('5411'), 'groceries');
    expect(categoryForMcc('5814'), 'food');
    expect(categoryForMcc('4121'), 'transport');
    expect(categoryForMcc('0000'), isNull);
    expect(categoryForMcc('9999'), isNull);
  });
}
