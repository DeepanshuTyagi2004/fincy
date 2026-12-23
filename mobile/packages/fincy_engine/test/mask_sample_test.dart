import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/privacy/mask_sample.dart';
import 'package:test/test.dart';

import 'support.dart';

/// The server's own check (`bank-requests.routes.ts`). NFKC and format
/// characters need no copy here: the sample is plain ASCII and the rupee sign.
/// Both sides also read `backend/test/fixtures/bank_samples.json`.
bool serverAccepts(String text, int max) {
  bool has(String pattern) =>
      RegExp(pattern, unicode: true, caseSensitive: false).hasMatch(text);
  return text.trim().isNotEmpty &&
      text.length <= max &&
      RegExp(r'^[\x20-\x7E\t\n\r₹]*$').hasMatch(text) &&
      !RegExp(r'[^\P{N}0]', unicode: true).hasMatch(text) &&
      !has(r'@|http|www|://') &&
      !has(r'[\p{L}\p{M}0-]\.\p{L}');
}

void main() {
  late FincyEngine engine;
  setUpAll(() async => engine = await openTestEngine());
  tearDownAll(() => engine.close());

  String mask(String text) {
    final out = engine.maskSample(text)!;
    expect(serverAccepts(out, maxSampleLength), isTrue, reason: out);
    return out;
  }

  test('keeps the banking words, hides names, numbers and addresses', () {
    expect(
      mask(
        'Rs.1,250.50 debited from a/c XX4321 on 05-Jun-26 to RAVI KUMAR '
        'via UPI ravi.k@okaxis Ref 612345678901. Avl.Bal INR 9,999.00 '
        '-HDFC Bank',
      ),
      'Rs.0,000.00 debited from a/c XX0000 on 00-Jun-00 to Xxxx Xxxx '
      'via UPI <upi> Ref 000000000000. Avl. Bal INR 0,000.00 -HDFC Bank',
    );
    expect(
      mask(
        'INR 5 spent at Sharma Stores. Mail care@hdfcbank.net or visit '
        'https://hdfc.bank.in/x?y=1 or bit.ly/ab12',
      ),
      'INR 0 spent at Xxxx Xxxx. Xxxx <email> or visit <link> or <link>',
    );
  });

  test('a name is hidden even when it is a month or part of a bank name', () {
    expect(mask('paid to June'), 'paid to Xxxx');
    expect(mask('paid to Utkarsh'), 'paid to Xxxx');
    expect(mask('Utkarsh Small Finance Bank'), 'Utkarsh Small Finance Bank');
    expect(mask('paid to रवि कुमार ₹२५०'), 'paid to Xxxx Xxxx ₹000');
  });

  test('a long message is cut at a space, an empty one is not offered', () {
    expect(mask('debited ' * 200), endsWith('debited'));
    expect(engine.maskSample('😀 \u200b'), isNull);
  });

  test('an OTP or login message is never offered', () {
    for (final text in [
      '123456 is your OTP for a txn of Rs 500. Do not share it.',
      '482913 - do not share this OTP with anyone',
      'Use one-time password 9981 to pay',
      'Your secret code is 8812',
      'You have logged in to HDFC net banking',
      'Login alert for your account',
      'Enter 445566 to verify your card',
      'आपका ओटीपी 1234 है',
    ]) {
      expect(engine.maskSample(text), isNull, reason: text);
    }
    // The warning every alert carries is no OTP message.
    mask('Rs 20 debited from a/c XX1234. Never share your OTP or PIN.');
  });

  test('the examples the server is tested with', () {
    final shared =
        jsonDecode(
              File(
                '../../../backend/test/fixtures/bank_samples.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    for (final e in (shared['masked']! as List).cast<Map<String, Object?>>()) {
      expect(mask(e['text']! as String), e['masked'], reason: '$e');
    }
  });

  test('a warning followed by digits never hides a code', () {
    for (final text in [
      'Rs 5000 will be debited. Do not share OTP 482913 with anyone.',
      'Rs 5000 debited. Do not share OTP 482913 with anyone.',
      'Rs 5000 debited. Do not share OTP: 482913',
      'Rs 5000 debited. Never share OTP. 482913',
      'Rs 5000 will be debited. Never share your OTP or PIN.',
      'Rs 5000 to be debited. Never share your OTP or PIN.',
      'Rs 5000 will be auto-debited. Never share your OTP or PIN.',
    ]) {
      expect(engine.maskSample(text), isNull, reason: text);
    }
    mask('Rs 20 debited. Never share your OTP with anyone. Call 18001234567');
  });

  test('nothing outside the allow list survives random input', () {
    final random = Random(7);
    const pieces = [
      'Ramesh', 'GUPTA', 'zorblax', 'रवि', 'Ελένη', '王伟', 'Müller', //
      'debited', 'Rs', 'to', 'May', 'HDFC', '9', '४', '½', '²', 'Ⅻ', '①', '９',
      '@', '＠', '.', '/', ':', ' ', '\n', '\t', '-', 'https://', 'www.', 'http',
      'com', 'in', 'bank', '€', '😀', '\u200b', '\u0001', 'XX', '₹', ',', 'bal',
      '<', '>', '<link>',
    ];
    final banks = {
      for (final b in engine.supportedBanks)
        ...b.name.toLowerCase().split(RegExp(r'[^\p{L}]+', unicode: true)),
    };
    final placeholder = RegExp('<(?:link|email|upi)>');
    final word = RegExp(r'[\p{L}\p{M}]+', unicode: true);
    var offered = 0;
    for (var run = 0; run < 3000; run++) {
      final text = [
        for (var i = random.nextInt(30); i > 0; i--)
          random.nextInt(5) == 0
              ? String.fromCharCode(random.nextInt(0x3000))
              : pieces[random.nextInt(pieces.length)],
      ].join();
      final out = engine.maskSample(text);
      if (out == null) continue;
      offered++;
      expect(
        serverAccepts(out, maxSampleLength),
        isTrue,
        reason: '$text => $out',
      );
      for (final m in word.allMatches(out.replaceAll(placeholder, ' '))) {
        final w = m[0]!;
        final lower = w.toLowerCase();
        expect(
          w == maskedWord ||
              sampleWords.contains(lower) ||
              sampleMonths.contains(lower) ||
              sampleBankShortNames.contains(lower) ||
              banks.contains(lower) ||
              RegExp(r'^[xX]+$').hasMatch(w),
          isTrue,
          reason: '$text => $out',
        );
      }
    }
    expect(offered, greaterThan(1000));
  });
}
