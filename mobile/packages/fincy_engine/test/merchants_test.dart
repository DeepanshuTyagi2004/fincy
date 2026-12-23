import 'dart:convert';

import 'package:fincy_engine/src/classify/merchants.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final dir = MerchantDirectory.fromJson(merchantsJson());
  final words = loadShopWords();

  test('gateway prefixes and company suffixes are cleaned', () {
    expect(cleanPayee('RAZ*SWIGGY'), 'SWIGGY');
    expect(cleanPayee('PYU*SWIGGY FOOD'), 'SWIGGY');
    expect(cleanPayee('RSP*SWIGGY PVT LTD FOO'), 'SWIGGY');
    expect(cleanPayee('ZEPTO MARKETPLACE PRIVATE LI'), 'ZEPTO');
    expect(cleanPayee('  Shop 24-7, Pune '), 'SHOP PUNE');
  });

  test('known brands match by name or UPI handle', () {
    expect(dir.match(counterparty: 'SWIGGY LIMITED')?.id, 'swiggy');
    expect(dir.match(counterparty: 'SWIGGY LTD')?.id, 'swiggy');
    expect(
      dir.match(counterparty: 'SWIGGY INSTAMART PRIVATE LIMIT')?.id,
      'instamart',
    );
    expect(dir.match(upiId: 'zomato.order@ybl')?.category, 'food');
    expect(dir.match(upiId: 'swiggyinstamart@icici')?.id, 'instamart');
    expect(dir.match(counterparty: 'GROWW INVEST TE')?.category, 'investments');
    expect(dir.match(counterparty: 'CRED CLUB')?.transfer, 'cardBill');
    expect(dir.match(upiId: 'cred.club@axisb')?.transfer, 'cardBill');
    expect(dir.match(counterparty: 'RAVI KUMAR'), isNull);
    expect(dir.match(counterparty: 'CREDITOR STORES'), isNull);
    expect(dir.match(upiId: '9876543210@ybl'), isNull);
    expect(dir.match(), isNull);
  });

  test('real-shape payee names resolve to the right entry', () {
    const expected = {
      'RAZ*SWIGGY': 'swiggy',
      'PYU*SWIGGY FOOD': 'swiggy',
      'RSP*SWIGGY PVT LTD FOO': 'swiggy',
      'ZEPTO MARKETPLACE PRIVATE LI': 'zepto',
      'ZOMATO LIMITED': 'zomato',
      'DISTRICT DINING': 'district_dining',
      'DISTRICT': 'district',
      'BIKANERVALA': 'bikanervala',
      'GOOGLE PLAY': 'googleplay',
      'CRED CLUB': 'cred',
      'MOBIKWIKMERCHAN': 'mobikwik_billpay',
      'DELHI METRO': 'dmrc',
      'RAPIDO': 'rapido',
      'JioHotstar': 'jiohotstar',
      'Dineout': 'dineout',
      'OPENROUTER, INC': 'openrouter',
      'EatSure': 'eatsure',
      '1MG TECHNOLOGIES': 'onemg',
      'BILLDESK*CC': 'billdesk_cc',
      'SLICE SMALL FINANCE BANK': 'slice',
      'HDFC CREDIT CARD': 'hdfccc',
      'SBI CARD': 'sbicard',
    };
    expected.forEach((raw, id) {
      expect(dir.match(counterparty: raw)?.id, id, reason: raw);
    });
  });

  test('people never read as merchants', () {
    const upi = [
      'dhananjay@oksbi',
      'dhanush123@paytm',
      'zara.khan@ybl',
      'miraj.patel@ybl',
      'simple.mehta@ybl',
      'credit.ravi@ybl',
      'akshaybata@ybl',
      'jacko@ybl',
      'shellyjain@okaxis',
      'titanya@ybl',
      'jiology@ybl',
      'apple.sharma@ybl',
      'sigla@ybl',
      'kessar@ybl',
      'chalosu@ybl',
    ];
    for (final id in upi) {
      expect(dir.match(upiId: id), isNull, reason: id);
    }
    const names = [
      'ZARA KHAN',
      'DHAN LAKSHMI',
      'DHAN RAJ',
      'OLA SHARMA',
      'JIO KUMAR',
      'CRED KUMAR',
      'SHELL SHARMA',
      'APPLE DEVI',
      'AMUL KUMARI',
      'UBER SINGH',
      'LIC KUMAR',
    ];
    for (final name in names) {
      expect(dir.match(counterparty: name), isNull, reason: name);
    }
  });

  test('strict forms still match real brands', () {
    expect(dir.match(upiId: 'swiggy.order@ybl')?.id, 'swiggy');
    expect(dir.match(upiId: 'zomato-order@ybl')?.id, 'zomato');
    expect(dir.match(upiId: 'blinkitjkb.rzp@ybl')?.id, 'blinkit');
    expect(dir.match(upiId: 'swiggy7@ybl')?.id, 'swiggy');
    expect(dir.match(upiId: 'jio.pay@ybl')?.id, 'jio');
    expect(dir.match(upiId: 'uber_pg2@ybl')?.id, 'uber');
    expect(dir.match(upiId: 'jio@ybl')?.id, 'jio');
    expect(dir.match(counterparty: 'OLA CABS')?.id, 'ola');
    expect(dir.match(counterparty: 'CRED CLUB')?.id, 'cred');
    expect(dir.match(counterparty: 'SHELL INDIA PETROLEUM')?.id, 'shell');
    expect(dir.match(counterparty: 'SWIGGY ANY WORDS')?.id, 'swiggy');
  });

  test('keywords categorise unknown shops', () {
    expect(keywordCategory('MOINUR VEGETABLE SUPPLIER', words), 'groceries');
    expect(keywordCategory('MAGGI HOTSPOT CAFE', words), 'food');
    expect(keywordCategory('SHIV MEDICAL STORE', words), 'health');
    expect(keywordCategory('Om Fuels', words), 'fuel');
    expect(keywordCategory('RAVI KUMAR', words), isNull);
  });

  test('the merchant list is well formed', () {
    final entries =
        ((jsonDecode(merchantsJson()) as Map<String, Object?>)['merchants']!
                as List<Object?>)
            .cast<Map<String, Object?>>();
    expect(entries.length, greaterThanOrEqualTo(250));
    final ids = <String>{};
    final aliases = <String>{};
    final hints = <String>{};
    for (final e in entries) {
      final id = e['id']! as String;
      expect(ids.add(id), isTrue, reason: 'duplicate id $id');
      expect(categoryKeys, contains(e['category']), reason: id);
      final entryAliases = (e['aliases']! as List<Object?>).cast<String>();
      expect(entryAliases, isNotEmpty, reason: id);
      for (final alias in entryAliases) {
        expect(aliases.add(alias), isTrue, reason: 'shared alias $alias');
        expect(dir.match(counterparty: alias)?.id, id, reason: alias);
      }
      for (final hint in (e['upi']! as List<Object?>).cast<String>()) {
        expect(hints.add(hint), isTrue, reason: 'shared hint $hint');
        expect(dir.match(upiId: '$hint@ybl')?.id, id, reason: hint);
      }
      if (e['transfer'] != null) expect(e['transfer'], 'cardBill');
    }
  });

  test('well-known brands carry an opaque ARGB brand colour', () {
    expect(dir.byId('swiggy')?.color, 0xFFFC8019);
    expect(dir.byId('district_dining')?.color, 0xFF6A2DD0);
    final root = jsonDecode(merchantsJson()) as Map<String, Object?>;
    expect(root['version'], 2);
  });

  group('fromJson rejects bad data', () {
    String directory(Map<String, Object?> patch) => jsonEncode({
      'merchants': [
        {
          'id': 'a',
          'name': 'A',
          'category': 'food',
          'aliases': ['A'],
          'upi': <String>[],
          ...patch,
        },
      ],
    });

    test('a colour that is not #RRGGBB', () {
      for (final bad in <Object>['red', '#FFF', 12]) {
        expect(
          () => MerchantDirectory.fromJson(directory({'color': bad})),
          throwsFormatException,
        );
      }
    });

    test('parent and intermediary: read, and bad parents refused', () {
      String two(String parentA, String? parentB) => jsonEncode({
        'merchants': [
          {
            'id': 'a',
            'name': 'A',
            'category': 'food',
            'aliases': ['A'],
            'upi': <String>[],
            'parent': parentA,
          },
          {
            'id': 'b',
            'name': 'B',
            'category': 'food',
            'aliases': ['B'],
            'upi': <String>[],
            'intermediary': true,
            'parent': ?parentB,
          },
        ],
      });
      final ok = MerchantDirectory.fromJson(two('b', null));
      expect(ok.byId('a')!.parent, 'b');
      expect(ok.byId('b')!.intermediary, isTrue);
      expect(ok.rootId(ok.byId('a')!), 'b');
      expect(ok.rootId(ok.byId('b')!), 'b');
      expect(ok.mentions(null, ok.byId('a')!), isFalse);
      expect(
        () => MerchantDirectory.fromJson(two('nobody', null)),
        throwsFormatException,
      );
      expect(
        () => MerchantDirectory.fromJson(two('b', 'a')),
        throwsFormatException,
      );
    });

    test('a subcategory: read, and one of another category refused', () {
      final ok = MerchantDirectory.fromJson(
        directory({'subcategory': 'delivery'}),
      );
      expect(ok.byId('a')!.subcategory, 'delivery');
      expect(
        MerchantDirectory.fromJson(directory({})).byId('a')!.subcategory,
        isNull,
      );
      for (final patch in <Map<String, Object?>>[
        {'subcategory': 'metro'},
        {'subcategory': 1},
        {'category': 'other', 'subcategory': 'delivery'},
      ]) {
        expect(
          () => MerchantDirectory.fromJson(directory(patch)),
          throwsFormatException,
          reason: '$patch',
        );
      }
    });

    test('not JSON, wrong shape, unknown category, shared alias', () {
      expect(() => MerchantDirectory.fromJson('nope'), throwsFormatException);
      expect(() => MerchantDirectory.fromJson('{}'), throwsFormatException);
      expect(
        () => MerchantDirectory.fromJson(directory({'category': 'unknown'})),
        throwsFormatException,
      );
      expect(
        () => MerchantDirectory.fromJson(directory({'aliases': 'A'})),
        throwsFormatException,
      );
      expect(
        () => MerchantDirectory.fromJson(
          jsonEncode({
            'merchants': [
              for (final id in ['a', 'b'])
                {
                  'id': id,
                  'name': id,
                  'category': 'food',
                  'aliases': ['SAME'],
                  'upi': <String>[],
                },
            ],
          }),
        ),
        throwsFormatException,
      );
    });
  });
}
