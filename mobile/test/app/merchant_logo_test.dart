import 'dart:convert';
import 'dart:io';

import 'package:fincy/app/merchant_logo.dart';
import 'package:fincy/app/merchant_logos.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('logo asset path for a bundled id', () {
    expect(
      merchantLogoAsset('swiggy', bundled: const {'swiggy'}),
      'assets/merchants/logos/swiggy.svg',
    );
    expect(merchantLogoAsset('swiggy'), 'assets/merchants/logos/swiggy.svg');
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
        .map((f) => f.uri.pathSegments.last.replaceAll('.svg', ''))
        .toSet();
    expect(files, bundledMerchantLogos);
  });
}
