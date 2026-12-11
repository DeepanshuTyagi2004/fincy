import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

// All strings below are synthetic: made-up VPAs, names and references in the
// shapes that real Indian UPI apps and Bharat QR stickers print.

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

String _bharat(List<String> fields) {
  final body = '000201${fields.join()}6304';
  return '$body${_crc(body).toRadixString(16).padLeft(4, '0').toUpperCase()}';
}

const _phonePePerson =
    'upi://pay?pa=9999999999@ybl&pn=ASHA%20VERMA&mc=0000&mode=02&purpose=00';
const _gpayPerson =
    'upi://pay?pa=asha.verma@okaxis&pn=Asha%20Verma&aid=uGICAgIDXyZ9h8Q';
const _paytmMerchant =
    'upi://pay?pa=paytmqr2810050501011abcdefg@paytm&pn=Sharma%20General%20Store'
    '&mc=5411&tr=PTMSB000111222333&tn=Payment%20to%20Sharma%20General%20Store'
    '&cu=INR&mode=02';
const _phonePeMerchant =
    'upi://pay?pa=Q123456789@ybl&pn=Tasty%20Bites&mc=5812&mode=02&purpose=00';
const _bharatPeMerchant =
    'upi://pay?pa=BHARATPE.0000000000@fbpe&pn=Auto%20Fuels&mc=5541';
const _withAmount =
    'upi://pay?pa=Q123456789@ybl&pn=Tasty%20Bites&mc=5812&am=150.00&cu=INR';
const _signed =
    'upi://pay?pa=shop.demo@okbank&pn=Demo%20Store&mc=5411&mode=02'
    '&orgid=000000&mid=DEMOMID01&tid=DEMOTID01&qrMedium=04&tr=DEMO0001'
    '&sign=MEUCIQDdemoSignatureBase64Only0000000000000000000AIgZZ%2Bdemo%3D%3D';

const _hdfcTail =
    '\nOn 05/12/26\nRef 634512345678\nNot You?\n'
    'Call 18002586161/SMS BLOCK UPI to 7308080808';

String _hdfcTo(String payee) =>
    'Sent Rs.250.00\nFrom HDFC Bank A/C *1234\nTo $payee$_hdfcTail';

void main() {
  group('real-world UPI URI shapes', () {
    test('PhonePe person: payee, no category', () {
      final qr = parseUpiQr(_phonePePerson)!;
      expect(qr.payeeAddress, '9999999999@ybl');
      expect(qr.payeeName, 'ASHA VERMA');
      expect(qr.mcc, '0000');
      expect(categoryForMcc(qr.mcc!), isNull);
      expect(qr.amount, isNull);
    });

    test('Google Pay person: extra aid param ignored, no mcc', () {
      final qr = parseUpiQr(_gpayPerson)!;
      expect(qr.payeeAddress, 'asha.verma@okaxis');
      expect(qr.payeeName, 'Asha Verma');
      expect(qr.mcc, isNull);
      expect(qr.uri, _gpayPerson);
    });

    test('Paytm Soundbox merchant: 5411 is groceries', () {
      final qr = parseUpiQr(_paytmMerchant)!;
      expect(qr.payeeAddress, 'paytmqr2810050501011abcdefg@paytm');
      expect(qr.payeeName, 'Sharma General Store');
      expect(qr.mcc, '5411');
      expect(categoryForMcc(qr.mcc!), 'groceries');
      expect(qr.uri, _paytmMerchant);
    });

    test('PhonePe merchant 5812 is food, BharatPe 5541 is fuel', () {
      final food = parseUpiQr(_phonePeMerchant)!;
      expect(food.payeeAddress, 'Q123456789@ybl');
      expect(food.payeeName, 'Tasty Bites');
      expect(categoryForMcc(food.mcc!), 'food');
      final fuel = parseUpiQr(_bharatPeMerchant)!;
      expect(fuel.payeeAddress, 'BHARATPE.0000000000@fbpe');
      expect(fuel.payeeName, 'Auto Fuels');
      expect(fuel.mcc, '5541');
      expect(categoryForMcc(fuel.mcc!), 'fuel');
    });

    test('am=150.00 is 15000 paise', () {
      expect(parseUpiQr(_withAmount)!.amount, const Paise(15000));
    });

    test('a signed merchant QR is accepted and forwarded unchanged', () {
      final qr = parseUpiQr(_signed)!;
      expect(qr.uri, _signed);
      expect(qr.payeeAddress, 'shop.demo@okbank');
      expect(qr.mcc, '5411');
    });

    test('scheme and keys in any case: accepted, keys lower-cased', () {
      final qr = parseUpiQr(
        'UPI://PAY?PA=Q123456789@ybl&PN=Tasty%20Bites&MC=5812&AM=10.50',
      )!;
      expect(qr.payeeAddress, 'Q123456789@ybl');
      expect(qr.payeeName, 'Tasty Bites');
      expect(qr.mcc, '5812');
      expect(qr.amount, const Paise(1050));
      expect(qr.uri, startsWith('UPI://PAY?'));
    });

    test('a repeated key in different case is refused', () {
      expect(parseUpiQr('upi://pay?pa=a.b@bank&PA=c.d@bank'), isNull);
    });
  });

  group('real-world Bharat QR (EMV)', () {
    test('tag 26 VPA, 52, 59, 54: parsed and converted to upi://pay', () {
      final raw = _bharat([
        _tlv('01', '12'),
        _tlv('26', _tlv('00', 'A000000524') + _tlv('01', 'q987654321@ybl')),
        _tlv('52', '5411'),
        _tlv('53', '356'),
        _tlv('54', '150.00'),
        _tlv('58', 'IN'),
        _tlv('59', 'Sharma General Store'),
        _tlv('60', 'Delhi'),
        _tlv('62', _tlv('05', 'DEMOREF1')),
      ]);
      final qr = parseUpiQr(raw)!;
      expect(qr.payeeAddress, 'q987654321@ybl');
      expect(qr.payeeName, 'Sharma General Store');
      expect(qr.mcc, '5411');
      expect(categoryForMcc(qr.mcc!), 'groceries');
      expect(qr.amount, const Paise(15000));
      expect(qr.uri, startsWith('upi://pay?pa=q987654321%40ybl&'));
      expect(qr.uri, contains('pn=Sharma+General+Store'));
      expect(qr.uri, contains('mc=5411'));
      expect(qr.uri, contains('am=150.00'));
      expect(qr.uri, contains('tr=DEMOREF1'));
      expect(qr.uri, endsWith('cu=INR'));
      // The converted URI reads back to the same fields.
      final again = parseUpiQr(qr.uri)!;
      expect(again.payeeAddress, qr.payeeAddress);
      expect(again.amount, qr.amount);
    });

    test('tag 28 VPA, no amount (static sticker)', () {
      final qr = parseUpiQr(
        _bharat([
          _tlv('01', '11'),
          _tlv('28', _tlv('00', 'A000000524') + _tlv('01', 'tea.stall@okbank')),
          _tlv('52', '5814'),
          _tlv('59', 'Chai Point'),
        ]),
      )!;
      expect(qr.payeeAddress, 'tea.stall@okbank');
      expect(qr.mcc, '5814');
      expect(qr.amount, isNull);
      expect(categoryForMcc(qr.mcc!), 'food');
    });

    test('a wrong CRC is refused', () {
      final good = _bharat([
        _tlv('26', _tlv('01', 'q987654321@ybl')),
        _tlv('52', '5411'),
      ]);
      final last = good.endsWith('0') ? '1' : '0';
      final bad = '${good.substring(0, good.length - 1)}$last';
      expect(parseUpiQr(good), isNotNull);
      expect(parseUpiQr(bad), isNull);
    });
  });

  group('scan to category, end to end', () {
    late FincyEngine engine;

    setUp(() async {
      engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
      );
    });
    tearDown(() => engine.close());

    // A bank debit SMS 5 minutes after the scan, in the exact shape of an
    // existing fixture template.
    IncomingSms sms(String fixtureName, {String? body}) {
      final f = loadFixtures().firstWhere((x) => x['name'] == fixtureName);
      return smsFromFixture(
        f,
        body: body,
        receivedAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
      );
    }

    Future<LedgerEntry> scanThenPay(String raw, IncomingSms message) async {
      await engine.recordScan(parseUpiQr(raw)!);
      final report = await engine.ingest([message]);
      expect(report.parsed, 1);
      await engine.reclassify();
      return (await engine.watchLedger().first).single;
    }

    test('merchant QR + SMS naming the payee: category and UPI id', () async {
      final e = await scanThenPay(
        _paytmMerchant,
        sms('hdfc_upi_sent', body: _hdfcTo('SHARMA GENERAL STORE')),
      );
      expect(e.categorySource, CategorySource.scan);
      expect(e.category, 'groceries');
      expect(e.counterparty, 'SHARMA GENERAL STORE');
      expect(e.upiId, 'paytmqr2810050501011abcdefg@paytm');
    });

    test('merchant QR + SMS with only the UPI id: name and category', () async {
      final e = await scanThenPay(
        'upi://pay?pa=ravi.k@okbank&pn=Auto%20Fuels&mc=5541',
        sms('kotak_upi_debit'),
      );
      expect(e.categorySource, CategorySource.scan);
      expect(e.category, 'fuel');
      expect(e.counterparty, 'Auto Fuels');
      expect(e.upiId, 'ravi.k@okbank');
    });

    test('food MCC through a name-only SMS', () async {
      final e = await scanThenPay(
        _phonePeMerchant,
        sms('hdfc_upi_sent', body: _hdfcTo('TASTY BITES')),
      );
      expect(e.category, 'food');
      expect(e.categorySource, CategorySource.scan);
      expect(e.upiId, 'Q123456789@ybl');
    });

    test('person QR (mc 0000): payee fills, no scan category', () async {
      final e = await scanThenPay(
        'upi://pay?pa=ravi.k@okbank&pn=ASHA%20VERMA&mc=0000&mode=02&purpose=00',
        sms('kotak_upi_debit'),
      );
      expect(e.counterparty, 'ASHA VERMA');
      expect(e.upiId, 'ravi.k@okbank');
      expect(e.categorySource, isNot(CategorySource.scan));
    });

    test('person QR with no mc at all (Google Pay): payee only', () async {
      final e = await scanThenPay(
        'upi://pay?pa=ravi.k@okbank&pn=Asha%20Verma&aid=uGICAgIDXyZ9h8Q',
        sms('kotak_upi_debit'),
      );
      expect(e.counterparty, 'Asha Verma');
      expect(e.categorySource, isNot(CategorySource.scan));
    });

    test('Bharat QR scan categorises its payment', () async {
      final raw = _bharat([
        _tlv('26', _tlv('00', 'A000000524') + _tlv('01', 'ravi.k@okbank')),
        _tlv('52', '5812'),
        _tlv('59', 'Tasty Bites'),
      ]);
      final e = await scanThenPay(raw, sms('kotak_upi_debit'));
      expect(e.category, 'food');
      expect(e.categorySource, CategorySource.scan);
      expect(e.counterparty, 'Tasty Bites');
    });
  });
}
