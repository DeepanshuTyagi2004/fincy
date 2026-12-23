import 'dart:convert';
import 'dart:io';

import 'package:fincy/app/merchant_logo.dart';
import 'package:fincy/app/merchant_logos.g.dart';
import 'package:fincy_engine/src/classify/merchants.dart'
    show MerchantDirectory;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a loose merchant name fills no subcategory', () {
    final directory = MerchantDirectory.fromJson(
      File('assets/parser/merchants.json').readAsStringSync(),
    );
    String? sub(String payee) =>
        directory.match(counterparty: payee)?.subcategory;
    for (final payee in [
      'DR LAL CHAND',
      'MIRAE ASSET CAPITAL MARKETS',
      'ICICI PRUDENTIAL AMC',
    ]) {
      expect(sub(payee), isNull, reason: payee);
    }
    expect(sub('DMRC'), 'metro');
  });

  test('logo asset path for a bundled id', () {
    expect(
      merchantLogoAsset('swiggy', bundled: const {'swiggy'}),
      'assets/merchants/logos/swiggy.svg',
    );
    expect(merchantLogoAsset('swiggy'), 'assets/merchants/logos/swiggy.svg');
  });

  test('Amazon Pay shows the Amazon logo', () {
    expect(
      merchantLogoAsset('amazon_pay', bundled: const {'amazon'}),
      'assets/merchants/logos/amazon.svg',
    );
    expect(
      merchantFullLogoAsset(
        'amazon_pay',
        bundled: const {'amazon': (ext: 'svg', bg: 0xFFFFFFFF, bleed: false)},
      ),
      'assets/merchants/logos/full/amazon.svg',
    );
  });

  test('null for an unbundled id or no id', () {
    expect(merchantLogoAsset('petrol_pump'), isNull);
    expect(merchantLogoAsset(null), isNull);
  });

  test('every bundled id is a known merchant with an asset file', () {
    final merchants =
        (jsonDecode(File('assets/parser/merchants.json').readAsStringSync())
                as Map<String, dynamic>)['merchants']
            as List<dynamic>;
    final known = {for (final m in merchants) (m as Map)['id'] as String};
    expect(bundledMerchantLogos, isNotEmpty);
    for (final id in bundledMerchantLogos) {
      expect(known, contains(id));
      expect(File('assets/merchants/logos/$id.svg').existsSync(), isTrue);
    }
  });

  test('no logo file is left unlisted', () {
    final files = Directory('assets/merchants/logos')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last.replaceAll('.svg', ''))
        .toSet();
    expect(files, bundledMerchantLogos);
  });

  test('full logo asset path, and it needs a bundled id', () {
    const bundled = {
      'blinkit': (ext: 'svg', bg: 0xFFF8CB46, bleed: false),
      'district': (ext: 'png', bg: null, bleed: true),
    };
    expect(
      merchantFullLogoAsset('blinkit', bundled: bundled),
      'assets/merchants/logos/full/blinkit.svg',
    );
    expect(
      merchantFullLogoAsset('district', bundled: bundled),
      'assets/merchants/logos/full/district.png',
    );
    expect(merchantFullLogoAsset('swiggy', bundled: bundled), isNull);
    expect(merchantFullLogoAsset(null, bundled: bundled), isNull);
  });

  test('every full logo is a known merchant with a file of its kind', () {
    final merchants =
        (jsonDecode(File('assets/parser/merchants.json').readAsStringSync())
                as Map<String, dynamic>)['merchants']
            as List<dynamic>;
    final known = {for (final m in merchants) (m as Map)['id'] as String};
    expect(bundledFullLogos, isNotEmpty);
    for (final MapEntry(:key, :value) in bundledFullLogos.entries) {
      expect(known, contains(key));
      expect(
        File('assets/merchants/logos/full/$key.${value.ext}').existsSync(),
        isTrue,
        reason: key,
      );
    }
    for (final id in ['blinkit', 'dineout', 'district']) {
      expect(bundledFullLogos, contains(id));
    }
  });

  test('no full logo file is left unlisted, and none is over 40 KB', () {
    final files = Directory('assets/merchants/logos/full').listSync();
    final names = files.map((f) => f.uri.pathSegments.last).toSet();
    expect(names, {
      for (final e in bundledFullLogos.entries) '${e.key}.${e.value.ext}',
    });
    for (final f in files.whereType<File>()) {
      expect(f.lengthSync(), lessThanOrEqualTo(40 * 1024), reason: f.path);
    }
  });

  test('a bundled SVG holds nothing active or external', () {
    final unsafe = RegExp(
      r'<script|<foreignObject|<image|\son[a-z]+\s*=|javascript:|https?://[^"\s]*\.(png|jpg|svg)',
      caseSensitive: false,
    );
    for (final f in Directory('assets/merchants/logos/full').listSync()) {
      if (f is File && f.path.endsWith('.svg')) {
        expect(unsafe.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
      }
    }
  });
}
