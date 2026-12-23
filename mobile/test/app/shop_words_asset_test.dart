import 'dart:io';

import 'package:fincy_engine/src/classify/shop_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the bundled shop-word library parses', () {
    final words = ShopWords.fromJson(
      File('assets/parser/shop_words.json').readAsStringSync(),
    );
    expect(words.strongCategory('SHARMA GENERAL STORE'), 'groceries');
    expect(words.weakOrStrongGuess('STYLE SALON')?.category, 'personal_care');
  });

  test('pubspec lists the shop-word asset', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/parser/shop_words.json'),
    );
  });
}
